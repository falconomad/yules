do $$ declare id uuid; v jsonb; m text; begin
  foreach m in array array['happy','energetic','calm','sensitive','irritated','tired'] loop
    id := pg_temp.couple(3);
    insert into public.day_logs (user_id, day, mood, symptoms, note, intimacy, flow, weight) values (id, current_date, m, '{cramps}', 'private words', 'protected', 'heavy', 61);
    v := pg_temp.his();
    perform pg_temp.ok(v ->> 'mood' = m and (v ->> 'from_her')::boolean, 'her own mood does not arrive: ' || m);
    perform pg_temp.ok(v -> 'symptoms' = '["cramps"]', 'her symptoms do not arrive');
    perform pg_temp.ok((select mood from public.messages where replace(him, '{her}', 'Ana') = v -> 'week' -> 0 ->> 'text') = m, 'the message does not fit her mood: ' || m);
    -- Exactly these fields, and nothing else.
    perform pg_temp.ok((select array_agg(k order by k) from jsonb_object_keys(v) k) = array['expecting','from_her','mood','name','renew','symptoms','week'], 'he gets other fields: ' || v::text);
    perform pg_temp.ok(v::text !~ 'private words|protected|heavy|61', 'something private arrives');
  end loop;

  -- Flirty is hers to say, and it brings its own message.
  update public.day_logs set mood = 'happy', symptoms = '{flirty}' where user_id = id;
  perform pg_temp.ok((select mood from public.messages where replace(him, '{her}', 'Ana') = pg_temp.his() -> 'week' -> 0 ->> 'text') = 'flirty', 'the flirty message does not arrive');

  -- A symptom without a mood must not bring the estimate back.
  update public.day_logs set mood = null, symptoms = '{headache}' where user_id = id;
  v := pg_temp.his();
  perform pg_temp.ok(v -> 'mood' = 'null' and v -> 'symptoms' = '["headache"]', 'a symptom without a mood is wrong: ' || v::text);
  perform pg_temp.ok((select mood from public.messages where replace(him, '{her}', 'Ana') = v -> 'week' -> 0 ->> 'text') = 'quiet', 'a symptom brings a message made from the calendar');

  -- A shared pregnancy arrives.
  delete from public.day_logs where user_id = id;
  update public.profiles set due_date = current_date + 100, share_pregnancy = true where user_id = id;
  v := pg_temp.his();
  perform pg_temp.ok((v ->> 'expecting')::boolean, 'a shared pregnancy does not arrive');
  perform pg_temp.ok((select mood from public.messages where replace(him, '{her}', 'Ana') = v -> 'week' -> 0 ->> 'text') = 'expecting', 'a shared pregnancy brings the wrong message');
end $$;
