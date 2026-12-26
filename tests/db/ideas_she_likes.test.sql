-- His ideas fit what she likes, on quiet days too. Then one of the three is an everyday one that has nothing to do with her likes. He never gets the list itself.
do $$ declare who uuid := pg_temp.couple(3); d int; quiet_ int; likes_ text[]; m text; v jsonb; begin
  update public.profiles set likes = '{tea,space}' where user_id = who;
  for d in 1 .. 30 loop
    select array_agg(distinct i.likes) filter (where i.likes is not null), count(*) filter (where i.situation = 'quiet') into likes_, quiet_ from public.lines i where i.id = any((public.his_day(who, current_date + d)).ideas);
    perform pg_temp.ok(likes_ <@ array['tea','space'] and cardinality(likes_) = 2, 'an idea she didn''t ask for: ' || likes_::text);
    perform pg_temp.ok(quiet_ = 1, 'a quiet day without an everyday idea');
  end loop;
  v := pg_temp.his();
  perform pg_temp.ok(jsonb_array_length(v -> 'ideas') = 3 and not v ? 'likes', 'the ideas are wrong: ' || v::text);
  foreach m in array array['happy','energetic','calm','sensitive','irritated','tired'] loop
    who := pg_temp.couple(3);
    update public.profiles set likes = '{walk,hugs}' where user_id = who;
    insert into public.day_logs (user_id, day, mood) values (who, current_date, m);
    perform pg_temp.ok((select count(*) filter (where i.situation = m) >= 1 from public.lines i where i.id = any((public.his_day(who, current_date)).ideas)), m || ': no idea fits how she feels');
    perform pg_temp.ok(not exists (select 1 from public.lines i where i.id = any((public.his_day(who, current_date)).ideas) and (m = 'tired' and i.likes = 'walk' or m = 'irritated' and i.likes = 'hugs')), m || ': an idea that doesn''t fit the day');
  end loop;
  perform pg_temp.be('authenticated', who);
  update public.profiles set likes = '{film}' where user_id = who;
  begin
    update public.profiles set likes = '{anything}' where user_id = who;
    raise exception 'an unknown wish is taken';
  exception when check_violation then null; end;
  reset role;
end $$;
