-- What the function "tell-partner" may send to his phone.
do $$ declare id uuid := pg_temp.couple(3); n jsonb; begin
  perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), null);
  perform pg_temp.ok(public.news_for(id, current_date) ->> 'state' = 'nothing', 'he is told something although she said nothing');
  insert into public.day_logs (user_id, day, mood) values (id, current_date, 'irritated');
  n := public.news_for(id, current_date);
  perform pg_temp.ok(n ->> 'state' = 'send', 'he is not told');
  perform pg_temp.ok(n ->> 'text' = 'Bo has something for you.', 'the words are on his lock screen although he never asked for that: ' || n::text);
  perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false);
  perform pg_temp.ok(public.news_for(id, current_date) ->> 'text' <> 'Bo has something for you.', 'he asked for the words and does not get them');
end $$;
-- A new connection starts private too.
do $$ declare id uuid := pg_temp.couple(3); begin
  perform pg_temp.ok((select push_hidden from public.partners where user_id = id), 'a new connection shows the words');
end $$;
