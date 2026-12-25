-- How she may feel is now worked out on her phone, from her own entries. The server only knows what she said.

-- Her message for a day: it fits what she reported. If she said nothing, it is one that fits any day.
create or replace function public.message_for(p_owner uuid, p_today date) returns public.messages
language plpgsql stable set search_path = '' as $$
declare
  wanted text; allow boolean; is_flirty boolean; n int; pick public.messages; prof public.profiles; l public.day_logs;
begin
  select * into prof from public.profiles where user_id = p_owner;
  select * into l from public.day_logs where user_id = p_owner and day = p_today;
  is_flirty := coalesce('flirty' = any(l.symptoms), false);
  wanted := case when is_flirty then 'flirty' when l.mood is not null then l.mood when prof.due_date is not null then 'expecting' else 'quiet' end;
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
  select coalesce(jsonb_agg(jsonb_build_object('day', d, 'text', m.her, 'mood', l.mood, 'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb)) order by d), '[]'::jsonb)
    from public.profiles p
   cross join lateral (select least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1) + n as d from generate_series(0, 13) n) days
    left join public.day_logs l on l.user_id = p.user_id and l.day = d
   cross join lateral public.message_for(p.user_id, d) m
   where p.user_id = auth.uid()
$$;

drop function public.mood_on(uuid, date);
drop function public.expected_mood(int, int, int);
