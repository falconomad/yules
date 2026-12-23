-- The phones plan their notifications ahead, so they also arrive without a connection.
create function public.my_week(p_today date default current_date) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('day', d, 'text', m.her, 'mood',
           coalesce(l.mood, public.expected_mood(d - (select max(s.start_date) from public.periods s where s.user_id = p.user_id and s.start_date <= d) + 1, p.cycle_length, p.period_length)),
           'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb)) order by d), '[]'::jsonb)
    from public.profiles p
   cross join lateral (select least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1) + n as d from generate_series(0, 9) n) days
    left join public.day_logs l on l.user_id = p.user_id and l.day = d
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
  -- Only today's mood and finished texts leave this function. No date, no day number, no phase, no moods of the days ahead.
  select jsonb_build_object('name', p.name,
      'mood', coalesce(l.mood, public.expected_mood(p_today - (select max(s.start_date) from public.periods s where s.user_id = owner_id and s.start_date <= p_today) + 1, p.cycle_length, p.period_length)),
      'from_her', l.mood is not null,
      'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb),
      'message', (public.message_for(owner_id, p_today)).him,
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text', (public.message_for(owner_id, p_today + n)).him) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

-- Deletes her account and, through the foreign keys, everything that belongs to it.
create function public.delete_account() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;

revoke all on function public.my_week(date), public.delete_account() from public, anon, authenticated;
grant execute on function public.my_week(date), public.delete_account() to authenticated;
drop function public.my_message(date);
