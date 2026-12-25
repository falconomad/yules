-- Also on the days she does say how she feels: neither his screen nor the instant message may change with a pregnancy she keeps to herself.
do $$ declare id uuid; m text; n int; before_ jsonb; after_ jsonb; begin
  foreach m in array array['happy','energetic','calm','sensitive','irritated','tired'] loop
    for n in -1 .. 1 loop
      id := pg_temp.couple(3);
      perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false);
      insert into public.day_logs (user_id, day, mood) values (id, current_date + n, m);
      before_ := jsonb_build_array(pg_temp.his(current_date + n), public.news_for(id, current_date + n));
      update public.profiles set due_date = current_date + 200 where user_id = id;
      after_ := jsonb_build_array(pg_temp.his(current_date + n), public.news_for(id, current_date + n));
      perform pg_temp.ok(before_ = after_, format('%s, day %s: he can tell that something has changed', m, n));
      -- Both ways to him say the same, or he would be told twice.
      perform pg_temp.ok(after_ -> 1 ->> 'text' = after_ -> 0 -> 'week' -> 0 ->> 'text', 'the instant message and his screen differ');
    end loop;
  end loop;
end $$;
