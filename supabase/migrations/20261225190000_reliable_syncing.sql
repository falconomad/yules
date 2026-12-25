-- Every change carries its own ID, so sending it twice does no harm, and every field of a day keeps its newest value.

-- When each field of a day was last edited, in milliseconds. A day with nothing in it stays, so that an older edit can't bring it back.
alter table public.day_logs add column edited jsonb not null default '{}' check (jsonb_typeof(edited) = 'object');

create function public.log_fields(l public.day_logs) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object('mood', l.mood, 'symptoms', to_jsonb(l.symptoms), 'flow', l.flow, 'intimacy', l.intimacy, 'pill', l.pill, 'mucus', l.mucus, 'weight', l.weight, 'temperature', l.temperature, 'note', l.note)
$$;

update public.day_logs l set edited = (
  select coalesce(jsonb_object_agg(f.key, (extract(epoch from l.updated_at) * 1000)::bigint), '{}')
    from jsonb_each(public.log_fields(l)) f where f.value not in ('null', '[]', 'false'));

-- Apps from before this write whole days without edit times. Whatever they change is stamped here.
create or replace function public.touch_log() returns trigger language plpgsql set search_path = '' as $$
declare stamp bigint := extract(epoch from clock_timestamp()) * 1000;
begin
  if tg_op = 'UPDATE' then
    new.updated_at := now();
    if new.edited is distinct from old.edited then return new; end if;
    new.edited := old.edited || (select coalesce(jsonb_object_agg(f.key, stamp), '{}') from jsonb_each(public.log_fields(new)) f where f.value is distinct from public.log_fields(old) -> f.key);
  elsif new.edited = '{}' then
    new.edited := (select coalesce(jsonb_object_agg(f.key, stamp), '{}') from jsonb_each(public.log_fields(new)) f where f.value not in ('null', '[]', 'false'));
  end if;
  return new;
end $$;
drop trigger touch on public.day_logs;
create trigger touch before insert or update on public.day_logs for each row execute function public.touch_log();

-- The changes that have arrived. Nobody can read this table from outside. It goes with the account.
create table public.changes (
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  id uuid not null,
  what text not null check (what in ('log','period','unperiod')),
  day date not null,
  edited_at bigint not null,
  arrived_at timestamptz not null default now(),
  primary key (user_id, id)
);
create index changes_by_day on public.changes (user_id, day) where what <> 'log';
alter table public.changes enable row level security;
revoke all on public.changes from anon, authenticated;

-- Her: takes a list of changes, oldest first, and answers for each one: ok, or rejected if it can never be saved.
--   {"id": uuid, "do": "log", "at": ms, "day": date, "set": {"mood": "happy", ...}}   only the fields that changed
--   {"id": uuid, "do": "period", "at": ms, "start": date, "end": date or null}
--   {"id": uuid, "do": "unperiod", "at": ms, "start": date}
-- `p_now` is the time on her phone while sending. A wrong clock is put right with it.
-- Any other trouble fails the whole call, nothing is stored, and the phone tries again later.
create function public.apply_changes(p_changes jsonb, p_now bigint default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  now_ bigint := extract(epoch from clock_timestamp()) * 1000;
  c jsonb; at_ bigint; day_ date; end_ date; what_ text; r public.day_logs; fresh jsonb; times jsonb; newer text;
  answers jsonb := '[]';
begin
  if me is null then raise exception 'not signed in' using errcode = '42501'; end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'array' or jsonb_array_length(p_changes) > 200 then raise exception 'not a list of changes' using errcode = '22023'; end if;
  -- One round at a time for each person, so two phones can't get in each other's way.
  perform 1 from public.profiles where user_id = me for update;
  for c in select value from jsonb_array_elements(p_changes) loop
    begin
      what_ := c ->> 'do';
      day_ := coalesce(c ->> 'day', c ->> 'start')::date;
      -- Never later than now: a clock that runs ahead must not win for ever.
      at_ := least((c ->> 'at')::bigint + now_ - coalesce(p_now, now_), now_);
      insert into public.changes (user_id, id, what, day, edited_at) values (me, (c ->> 'id')::uuid, what_, day_, at_) on conflict do nothing;
      if found then
        if what_ = 'log' then
          if jsonb_typeof(c -> 'set') is distinct from 'object' or exists (select 1 from jsonb_object_keys(c -> 'set') k where k not in ('mood','symptoms','flow','intimacy','pill','mucus','weight','temperature','note')) then
            raise exception 'unknown field' using errcode = '22023';
          end if;
          insert into public.day_logs (user_id, day) values (me, day_) on conflict do nothing;
          select * into r from public.day_logs where user_id = me and day = day_;
          select jsonb_object_agg(f.key, f.value), jsonb_object_agg(f.key, at_) into fresh, times
            from jsonb_each(c -> 'set') f where at_ >= coalesce((r.edited ->> f.key)::bigint, 0);
          if fresh is not null then
            r := jsonb_populate_record(r, fresh);
            update public.day_logs set mood = r.mood, symptoms = r.symptoms, flow = r.flow, intimacy = r.intimacy, pill = r.pill, mucus = r.mucus,
                   weight = r.weight, temperature = r.temperature, note = r.note, edited = r.edited || times
             where user_id = me and day = day_;
          end if;
        else
          -- Has she already changed this period later, on another phone? Then that stands.
          select x.what into newer from public.changes x
           where x.user_id = me and x.what <> 'log' and x.edited_at > at_ and abs(x.day - day_) < 15 order by x.edited_at desc limit 1;
          end_ := (c ->> 'end')::date;
          if newer is null then
            if what_ = 'period' then perform public.record_period(day_, end_); else perform public.remove_period(day_); end if;
          elsif newer = 'period' and what_ = 'period' and end_ is not null then
            -- The later change didn't know when it ended, this one does.
            update public.periods set end_date = end_ where user_id = me and end_date is null and abs(start_date - day_) < 15 and end_ between start_date and start_date + 14;
            perform public.learn(me);
          end if;
        end if;
      end if;
      answers := answers || jsonb_build_object('id', c -> 'id', 'state', 'ok');
    exception when data_exception or integrity_constraint_violation or raise_exception then
      answers := answers || jsonb_build_object('id', c -> 'id', 'state', 'rejected', 'why', sqlstate);
    end;
  end loop;
  -- Far longer than any phone waits with a change.
  delete from public.changes where user_id = me and arrived_at < now() - interval '1 year';
  return answers;
end $$;

revoke all on function public.log_fields(public.day_logs), public.apply_changes(jsonb, bigint) from public, anon, authenticated;
-- The trigger runs with her own rights when an older app writes a day directly.
grant execute on function public.log_fields(public.day_logs) to authenticated;
grant execute on function public.apply_changes(jsonb, bigint) to authenticated;
