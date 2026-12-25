-- Installed apps plan his mornings from `week`, so it keeps seven days. Only today may say anything about her.
do $$ declare id uuid := pg_temp.couple(3); w jsonb; begin
  insert into public.day_logs (user_id, day, mood) select id, current_date + n, 'irritated' from generate_series(0, 6) n;
  w := pg_temp.his() -> 'week';
  perform pg_temp.ok(jsonb_array_length(w) = 7 and w -> 0 ->> 'day' = current_date::text, 'the installed apps need seven days, starting today');
  perform pg_temp.ok((select count(distinct x ->> 'text') from jsonb_array_elements(w) with ordinality t(x, n) where n > 1) = 1, 'the days ahead differ');
  perform pg_temp.ok(not exists (select 1 from jsonb_array_elements(w) with ordinality t(x, n) join public.messages m on replace(m.him, '{her}', 'Ana') = x ->> 'text' where n > 1), 'a day ahead carries a message made for a mood');
end $$;
