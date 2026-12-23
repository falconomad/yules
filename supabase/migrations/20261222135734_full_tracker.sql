-- Everything a full tracker needs. Private entries live in day_logs too, but partner_view names its columns one by one: mood and symptoms, nothing else.
alter table public.day_logs alter column mood drop not null;
alter table public.day_logs drop constraint day_logs_symptoms_check;
alter table public.day_logs add constraint day_logs_symptoms_check check (symptoms <@ array['cramps','bloating','headache','acne','backache','breasts','cravings','nausea','fatigue','insomnia','dizzy','tummy','hot','flirty']);
alter table public.day_logs
  add column flow text check (flow in ('spotting','light','medium','heavy')),
  add column intimacy text check (intimacy in ('protected','unprotected')),
  add column pill boolean not null default false,
  add column mucus text check (mucus in ('dry','sticky','creamy','eggwhite')),
  add column weight numeric(5,2) check (weight between 20 and 400),
  add column temperature numeric(4,2) check (temperature between 33 and 43),
  add column note text check (char_length(note) <= 2000);

alter table public.periods add column end_date date, add constraint periods_end_check check (end_date between start_date and start_date + 14);

alter table public.profiles drop constraint profiles_cycle_length_check, drop constraint profiles_period_length_check;
alter table public.profiles
  add constraint profiles_cycle_length_check check (cycle_length between 20 and 90),
  add constraint profiles_period_length_check check (period_length between 1 and 14),
  add column learns boolean not null default true,
  add column reminders jsonb not null default '{}' check (jsonb_typeof(reminders) = 'object' and pg_column_size(reminders) < 4000),
  add column theme text not null default 'mood' check (theme in ('mood','rose','lilac','peach','mint','butter')),
  add column due_date date,
  add column share_pregnancy boolean not null default false;

-- Works out her usual lengths again, unless she has set them herself.
create function public.learn(p_owner uuid) returns void
language sql set search_path = '' as $$
  update public.profiles p set
    cycle_length = coalesce((select round(avg(gap)) from (select gap from (select start_date, start_date - lag(start_date) over (order by start_date) as gap from public.periods where user_id = p_owner) g where gap between 20 and 90 order by start_date desc limit 6) r), p.cycle_length),
    period_length = coalesce((select round(avg(len)) from (select end_date - start_date + 1 as len from public.periods where user_id = p_owner and end_date is not null order by start_date desc limit 6) r), p.period_length)
   where p.user_id = p_owner and p.learns;
$$;

drop function public.record_period(date);
create function public.record_period(p_start date, p_end date default null) returns void
language plpgsql security invoker set search_path = '' as $$
declare old_end date;
begin
  if p_start is null or p_start > current_date + 1 or p_start < current_date - 800 or p_end > current_date + 1 then raise exception 'date out of range' using errcode = '22008'; end if;
  -- A date within two weeks of a known start corrects that one. Its end stays if it still fits.
  select end_date into old_end from public.periods where user_id = auth.uid() and abs(start_date - p_start) < 15 order by abs(start_date - p_start) limit 1;
  delete from public.periods where user_id = auth.uid() and abs(start_date - p_start) < 15;
  insert into public.periods (user_id, start_date, end_date) values (auth.uid(), p_start, coalesce(p_end, case when old_end between p_start and p_start + 14 then old_end end));
  perform public.learn(auth.uid());
end $$;

create function public.remove_period(p_start date) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  if (select count(*) from public.periods where user_id = auth.uid()) < 2 then raise exception 'the last one stays' using errcode = '22023'; end if;
  delete from public.periods where user_id = auth.uid() and start_date = p_start;
  perform public.learn(auth.uid());
end $$;

-- The mood of a day: what she said, else the forecast. No forecast during a pregnancy.
create function public.mood_on(p_owner uuid, p_day date) returns text
language sql stable set search_path = '' as $$
  select coalesce(l.mood, case when p.due_date is null then public.expected_mood(
           p_day - (select max(s.start_date) from public.periods s where s.user_id = p_owner and s.start_date <= p_day) + 1, p.cycle_length, p.period_length) end)
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_day where p.user_id = p_owner
$$;

create or replace function public.message_for(p_owner uuid, p_today date) returns public.messages
language plpgsql stable set search_path = '' as $$
declare
  wanted text; allow boolean; is_flirty boolean; n int; pick public.messages; prof public.profiles;
begin
  select * into prof from public.profiles where user_id = p_owner;
  is_flirty := exists (select 1 from public.day_logs l where l.user_id = p_owner and l.day = p_today and 'flirty' = any(l.symptoms));
  wanted := case when is_flirty then 'flirty' else coalesce(public.mood_on(p_owner, p_today), case when prof.due_date is null then null when prof.share_pregnancy then 'expecting' else 'calm' end) end;
  allow := is_flirty or (prof.cheeky and prof.due_date is null);
  select count(*) into n from public.messages m where m.mood = wanted and (allow or not m.cheeky);
  if n = 0 then return null; end if;
  select m.* into pick from public.messages m where m.mood = wanted and (allow or not m.cheeky)
   order by m.id offset ((p_today - date '2000-01-01') % n) limit 1;
  pick.her := replace(pick.her, '{him}', coalesce((select x.name from public.partners x where x.user_id = p_owner), 'your person'));
  pick.him := replace(pick.him, '{her}', prof.name);
  return pick;
end $$;

create or replace function public.my_week(p_today date default current_date) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('day', d, 'text', m.her, 'mood', public.mood_on(p.user_id, d),
           'symptoms', coalesce((select to_jsonb(l.symptoms) from public.day_logs l where l.user_id = p.user_id and l.day = d), '[]'::jsonb)) order by d), '[]'::jsonb)
    from public.profiles p
   cross join lateral (select least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1) + n as d from generate_series(0, 13) n) days
   cross join lateral public.message_for(p.user_id, d) m
   where p.user_id = auth.uid()
$$;

create or replace function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid;
  result jsonb;
begin
  if p_token is null or char_length(p_token) <> 64 then return null; end if;
  update public.partners set last_seen = now()
   where token_hash = sha256(convert_to(p_token, 'UTF8')) returning user_id into owner_id;
  if owner_id is null then return null; end if;
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  -- Only today's mood, her symptoms and finished texts leave this function. A pregnancy only if she shares it.
  select jsonb_build_object('name', p.name,
      'mood', public.mood_on(owner_id, p_today),
      'from_her', l.mood is not null,
      'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb),
      'expecting', p.due_date is not null and p.share_pregnancy,
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text', (public.message_for(owner_id, p_today + n)).him) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

revoke all on function public.learn(uuid), public.record_period(date, date), public.remove_period(date), public.mood_on(uuid, date) from public, anon, authenticated;
-- learn runs with her own rights, so she can only ever change her own row.
grant execute on function public.learn(uuid), public.record_period(date, date), public.remove_period(date) to authenticated;

insert into public.messages (mood, cheeky, her, him) values
  ('expecting', false, 'You’re building a person. Sit down whenever you like.', 'She’s building a person. You can at least carry the shopping.'),
  ('expecting', false, 'Snacks are now a team decision, and the team says yes.', 'Restock the snacks. Ask which ones today, because it changed.'),
  ('expecting', false, 'Nap first. Everything else can queue.', 'Guard her nap like it’s the last pastry in the shop.'),
  ('expecting', false, 'Your feet called. They would like to be up.', 'Offer a foot rub. No timer, no commentary.'),
  ('expecting', false, 'You’re doing something enormous on an ordinary day.', 'Tell her she’s doing brilliantly. Then do the washing-up.'),
  ('expecting', false, 'Write down one question for your next appointment.', 'Ask when the next appointment is, and be there if she wants you.'),
  ('expecting', false, 'Today’s glow may also just be the fridge light. Both suit you.', 'Take one job off her list for good. Not just for today.');
