-- She enters one date. yules works out the mood of every day, and day_logs only holds her corrections.
alter table public.day_logs drop constraint day_logs_mood_check;
alter table public.day_logs add constraint day_logs_mood_check check (mood in ('happy','energetic','calm','sensitive','irritated','tired'));

-- p_day is 1 on the first day of a period. Past the expected date it waits for her instead of starting a new cycle by itself.
create function public.expected_mood(p_day int, p_cycle int, p_period int) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_day < 1 or p_day > p_cycle + 14 then null
    when p_day <= least(2, p_period) then 'tired'
    when p_day <= p_period then 'sensitive'
    when p_day < p_cycle - 19 then 'energetic'
    when p_day <= p_cycle - 13 then 'happy'
    when p_day < p_cycle - 6 then 'calm'
    when p_day < p_cycle - 3 then 'sensitive'
    else 'irritated' end
$$;

-- Records a start and learns from it: the cycle length becomes the average of her last six cycles.
-- A date within two weeks of a known start corrects that one.
create function public.record_period(p_start date) returns int
language plpgsql security invoker set search_path = '' as $$
declare learned int;
begin
  if p_start is null or p_start > current_date + 1 or p_start < current_date - 400 then raise exception 'date out of range' using errcode = '22008'; end if;
  delete from public.periods where user_id = auth.uid() and abs(start_date - p_start) < 15;
  insert into public.periods (user_id, start_date) values (auth.uid(), p_start);
  select round(avg(gap)) into learned from (
    select gap from (select start_date, start_date - lag(start_date) over (order by start_date) as gap from public.periods where user_id = auth.uid()) g
    where gap between 20 and 45 order by start_date desc limit 6) recent;
  if learned is not null then update public.profiles set cycle_length = learned where user_id = auth.uid(); end if;
  return coalesce(learned, (select cycle_length from public.profiles where user_id = auth.uid()));
end $$;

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
  -- Only the finished mood leaves this function. No date, no day number, no phase.
  select jsonb_build_object('name', p.name,
      'mood', coalesce(l.mood, public.expected_mood(p_today - (select max(s.start_date) from public.periods s where s.user_id = owner_id and s.start_date <= p_today) + 1, p.cycle_length, p.period_length)),
      'from_her', l.mood is not null,
      'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

revoke all on function public.expected_mood(int, int, int), public.record_period(date) from public, anon, authenticated;
grant execute on function public.record_period(date) to authenticated;
