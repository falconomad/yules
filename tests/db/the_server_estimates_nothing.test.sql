do $$ declare id uuid; w jsonb; first_ jsonb; n int; begin
  -- Her week is the same on every day of her cycle, as long as she says nothing.
  foreach n in array array[0, 1, 4, 9, 14, 20, 25, 27, 35, 60] loop
    id := pg_temp.couple(n);
    perform pg_temp.be('authenticated', id); w := public.my_week(current_date); reset role;
    first_ := coalesce(first_, w);
    perform pg_temp.ok(w = first_, format('cycle day %s changes her messages', n + 1));
    perform pg_temp.ok(jsonb_array_length(w) = 14 and not exists (select 1 from jsonb_array_elements(w) d where d -> 'mood' <> 'null' or d ->> 'text' is null), 'an estimate, or no message: ' || w::text);
  end loop;
  -- What she says is still answered.
  insert into public.day_logs (user_id, day, mood) values (id, current_date, 'tired');
  perform pg_temp.be('authenticated', id); w := public.my_week(current_date) -> 0; reset role;
  perform pg_temp.ok(w ->> 'mood' = 'tired' and exists (select 1 from public.messages m where m.mood = 'tired' and replace(m.her, '{him}', 'Tom') = w ->> 'text'), 'her own mood is not answered: ' || w::text);
  -- She knows about her pregnancy, whether she shares it or not.
  update public.profiles set due_date = current_date + 90 where user_id = id;
  perform pg_temp.be('authenticated', id); w := public.my_week(current_date) -> 1; reset role;
  perform pg_temp.ok(exists (select 1 from public.messages m where m.mood = 'expecting' and m.her = w ->> 'text'), 'the message does not fit her pregnancy');
  -- No rule for moods is left anywhere.
  perform pg_temp.ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and (p.proname in ('expected_mood','mood_on') or p.prosrc ~ 'expected_mood|mood_on')), 'an estimate is left on the server');
end $$;
