-- If she says nothing, his phone gets one and the same answer: on every day of every cycle, late, very late,
-- and during a pregnancy she has not shared.
do $$ declare first jsonb; now_ jsonb; l int; p int; d int; day_ int; id uuid; begin
  foreach l in array array[21, 28, 35, 60] loop
    foreach p in array array[3, 5, 7] loop
      for d in 0 .. l + 20 loop
        id := pg_temp.couple(d, l, p);
        for day_ in -1 .. 1 loop
          now_ := pg_temp.his(current_date + day_) - 'week' || jsonb_build_object('texts', (select jsonb_agg(x -> 'text') from jsonb_array_elements(pg_temp.his() -> 'week') x));
          first := coalesce(first, now_);
          perform pg_temp.ok(now_ = first, format('cycle %s, period %s, day %s, asked for day %s: he can tell', l, p, d + 1, day_));
        end loop;
      end loop;
    end loop;
  end loop;
  id := pg_temp.couple(19);
  update public.profiles set due_date = current_date + 200 where user_id = id;
  now_ := pg_temp.his() - 'week' || jsonb_build_object('texts', (select jsonb_agg(x -> 'text') from jsonb_array_elements(pg_temp.his() -> 'week') x));
  perform pg_temp.ok(now_ = first, 'he can tell that there is a pregnancy she has not shared');
  update public.profiles set cheeky = false where user_id = id;
  now_ := pg_temp.his() - 'week' || jsonb_build_object('texts', (select jsonb_agg(x -> 'text') from jsonb_array_elements(pg_temp.his() -> 'week') x));
  perform pg_temp.ok(now_ = first, 'he can tell which messages she chose');
end $$;
