-- The same message never comes back within 60 days: in none of the situations, and not when they change from day to day.
do $$ declare who uuid; s text; bold boolean; n int; again int; days int := 200; all_ text[] := array['quiet','happy','energetic','calm','sensitive','irritated','tired','flirty','expecting']; begin
  foreach s in array all_ || 'mixed'::text loop
    foreach bold in array array[true, false] loop
      who := pg_temp.couple(3);
      update public.profiles set cheeky = bold, due_date = case when s = 'expecting' then current_date + 100 end, share_pregnancy = true where user_id = who;
      insert into public.day_logs (user_id, day, mood, symptoms)
        select who, current_date + d, case when s in ('quiet','expecting') or (s = 'mixed' and d % 3 = 0) then null when s = 'flirty' then 'happy' when s = 'mixed' then all_[2 + d % 6] else s end,
               case when s = 'flirty' then '{flirty}'::text[] else '{}' end from generate_series(1, days) d;
      perform public.his_day(who, current_date + d) from generate_series(1, days) d;
      select count(*), min(b.day - a.day) into n, again from public.told a join public.told b on b.user_id = a.user_id and b.open = a.open and b.close = a.close and b.day > a.day where a.user_id = who;
      perform pg_temp.ok((select count(*) from public.told t where t.user_id = who) = days, s || ': a day has no message');
      perform pg_temp.ok(s = 'mixed' or not exists (select 1 from public.told t where t.user_id = who and t.situation <> s), s || ': the wrong kind of message');
      perform pg_temp.ok(coalesce(again, 60) >= 60, format('%s: the same message after %s days', s, again));
      -- Neighbouring days don't begin or end alike either, and bring other ideas.
      perform pg_temp.ok(not exists (select 1 from public.told a join public.told b on b.user_id = a.user_id and b.day = a.day + 1 and (b.open = a.open or b.close = a.close or b.ideas && a.ideas) where a.user_id = who), s || ': two days in a row are too much alike');
      perform pg_temp.ok(bold and s <> 'expecting' or not exists (select 1 from public.told t join public.lines i on i.id in (t.open, t.close) and i.cheeky where t.user_id = who and s <> 'flirty'), s || ': cheeky although she doesn''t want that');
    end loop;
  end loop;
  -- A line is long gone, and he is gone: nothing of it stays.
  update public.told set day = current_date - 70 where user_id = who and day = current_date + 1;
  perform public.his_day(who, current_date);
  perform pg_temp.ok((select min(day) from public.told where user_id = who) >= current_date - 61, 'old days are kept');
  delete from public.partners where user_id = who;
  perform pg_temp.ok(not exists (select 1 from public.told where user_id = who), 'something stays after he is gone');
end $$;
-- The day itself never changes under his eyes, and changes with what she says.
do $$ declare who uuid := pg_temp.couple(3); a jsonb := pg_temp.his(); b jsonb; begin
  perform pg_temp.ok(pg_temp.his() = a, 'the same day looks different the second time');
  insert into public.day_logs (user_id, day, mood) values (who, current_date, 'tired');
  b := pg_temp.his();
  perform pg_temp.ok(b -> 'week' <> a -> 'week', 'her mood changes nothing');
  delete from public.day_logs where user_id = who;
  perform pg_temp.ok(pg_temp.his() = a, 'taking it back doesn''t bring the day back');
end $$;
