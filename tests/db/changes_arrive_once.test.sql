create function pg_temp.ms() returns bigint language sql as $$ select (extract(epoch from clock_timestamp()) * 1000)::bigint $$;
create function pg_temp.log(p_set jsonb, p_at bigint default pg_temp.ms(), p_day date default current_date, p_id uuid default gen_random_uuid()) returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'do', 'log', 'at', p_at, 'day', p_day, 'set', p_set) $$;
create function pg_temp.send(p_id uuid, p_changes jsonb, p_now bigint default null) returns jsonb language plpgsql as $$
declare a jsonb; begin perform pg_temp.be('authenticated', p_id); a := public.apply_changes(p_changes, p_now); reset role; return a; end $$;
create function pg_temp.states(a jsonb) returns text language sql as $$ select string_agg(x ->> 'state', ',' order by n) from jsonb_array_elements(a) with ordinality t(x, n) $$;

do $$ declare id uuid := pg_temp.couple(40); c jsonb; l public.day_logs; now_ bigint := pg_temp.ms(); key uuid := gen_random_uuid(); begin
  -- Repeating is harmless, also after something newer.
  c := pg_temp.log('{"mood":"happy","note":"one"}', now_ - 5000);
  perform pg_temp.ok(pg_temp.states(pg_temp.send(id, jsonb_build_array(c, c))) = 'ok,ok', 'a repeated change is refused');
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"mood":"tired"}', now_ - 4000)));
  perform pg_temp.send(id, jsonb_build_array(c));
  select * into l from public.day_logs where user_id = id;
  perform pg_temp.ok(l.mood = 'tired' and l.note = 'one', 'a repeated change overwrote a newer one');

  -- Two phones: a mood and a note survive side by side, and an older edit that arrives late loses only its own field.
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"note":"late","weight":61.5}', now_ - 9000)));
  select * into l from public.day_logs where user_id = id;
  perform pg_temp.ok(l.mood = 'tired' and l.note = 'one' and l.weight = 61.5, 'two phones overwrite each other');

  -- A clock two days ahead is put right, and can't win for ever.
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"note":"clock ahead"}', now_ - 3000 + 172800000)), now_ + 172800000);
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"note":"after"}')));
  perform pg_temp.ok((select note from public.day_logs where user_id = id) = 'after', 'a wrong clock wins');
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"note":"far ahead"}', pg_temp.ms() + 999999999), pg_temp.log('{"note":"last"}', pg_temp.ms() + 999999999)));
  perform pg_temp.ok((select note from public.day_logs where user_id = id) = 'last', 'the order within one phone is lost');
  perform pg_temp.send(id, (select jsonb_agg(pg_temp.log(jsonb_build_object('note', 'word ' || n), pg_temp.ms() + 999999999) order by n) from generate_series(1, 150) n));
  perform pg_temp.ok((select note from public.day_logs where user_id = id) = 'word 150', 'of many changes at the same moment the last one is lost');
  -- A clock two days behind doesn't make her newest words lose.
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"note":"clock behind"}', pg_temp.ms() - 172800000)), pg_temp.ms() - 172800000);
  perform pg_temp.ok((select note from public.day_logs where user_id = id) = 'clock behind', 'a slow clock loses her words');

  -- Clearing a day stays cleared.
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"mood":null,"symptoms":[],"note":null,"weight":null}')));
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"mood":"happy"}', now_ - 8000)));
  perform pg_temp.ok((select mood is null and note is null from public.day_logs where user_id = id), 'an old edit brings back what she cleared');
  perform pg_temp.ok(pg_temp.his() ->> 'mood' is null and pg_temp.his() -> 'week' -> 0 ->> 'text' is not null and pg_temp.about(pg_temp.his() -> 'week' -> 0 ->> 'text') = 'quiet', 'a cleared day does not look quiet to him');

  -- One bad change is named, and the ones around it arrive.
  c := pg_temp.send(id, jsonb_build_array(pg_temp.log('{"mood":"calm"}'), pg_temp.log('{"mood":"nonsense"}'), pg_temp.log('{"user_id":"x"}'), pg_temp.log('{"weight":"heavy"}'), '{"id":"no","do":"log"}'::jsonb, '{"do":"drop"}'::jsonb, pg_temp.log('{"flow":"light"}')));
  perform pg_temp.ok(pg_temp.states(c) = 'ok,rejected,rejected,rejected,rejected,rejected,ok', 'wrong answers: ' || c::text);
  perform pg_temp.ok((select mood = 'calm' and flow = 'light' from public.day_logs where user_id = id), 'a bad change stops the others');
end $$;

-- Periods
do $$ declare id uuid := pg_temp.couple(40); d date := current_date - 10; now_ bigint := pg_temp.ms(); a jsonb; b jsonb; begin
  a := jsonb_build_object('id', gen_random_uuid(), 'do', 'period', 'at', now_ - 5000, 'start', d, 'end', d + 4);
  b := jsonb_build_object('id', gen_random_uuid(), 'do', 'period', 'at', now_ - 3000, 'start', d + 1);
  -- The newer correction arrives first. The older one only adds the end.
  perform pg_temp.send(id, jsonb_build_array(b)); perform pg_temp.send(id, jsonb_build_array(a)); perform pg_temp.send(id, jsonb_build_array(a, b));
  perform pg_temp.ok((select count(*) from public.periods where user_id = id) = 2 and exists (select 1 from public.periods where user_id = id and start_date = d + 1 and end_date = d + 4), 'periods from two phones are mixed up');
  perform pg_temp.send(id, jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'do', 'unperiod', 'at', now_, 'start', d + 1)));
  perform pg_temp.send(id, jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'do', 'period', 'at', now_ - 1000, 'start', d)));
  perform pg_temp.ok((select count(*) from public.periods where user_id = id) = 1, 'a removed period comes back');
end $$;

-- An app from before this writes whole days. Its changes get a time too.
do $$ declare id uuid := pg_temp.couple(3); now_ bigint := pg_temp.ms(); begin
  perform pg_temp.be('authenticated', id);
  insert into public.day_logs (day, mood, note) values (current_date, 'happy', 'old app') on conflict (user_id, day) do update set mood = excluded.mood, note = excluded.note;
  insert into public.day_logs (day, mood, note) values (current_date, 'calm', 'old app') on conflict (user_id, day) do update set mood = excluded.mood, note = excluded.note;
  reset role;
  perform pg_temp.send(id, jsonb_build_array(pg_temp.log('{"mood":"tired","flow":"light"}', now_ - 60000)));
  perform pg_temp.ok((select mood = 'calm' and flow = 'light' from public.day_logs where user_id = id), 'an older edit overwrites the older app');
end $$;

-- Someone else's day can't be reached, and without a login nothing works.
do $$ declare id uuid := pg_temp.couple(3); other uuid := gen_random_uuid(); begin
  insert into auth.users values (other); insert into public.profiles (user_id, name) values (other, 'Eve');
  perform pg_temp.send(other, jsonb_build_array(pg_temp.log('{"note":"eve"}') || jsonb_build_object('who', id, 'user_id', id)));
  perform pg_temp.ok(not exists (select 1 from public.day_logs where user_id = id), 'someone else can write into her diary');
  perform pg_temp.ok(not has_table_privilege('authenticated', 'public.changes', 'select, insert, update, delete'), 'the list of changes is open');
end $$;
