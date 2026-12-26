-- Nothing rings at night where he is, and his phone is woken once each morning, the same whatever she said.
create function pg_temp.zone(p_hour int) returns text language sql as $$ -- a place where it is this hour now
  select 'Etc/GMT' || case when o > 0 then '-' || o when o < 0 then '+' || -o else '' end from (select (p_hour - extract(hour from now() at time zone 'UTC')::int + 36) % 24 - 12 as o) x $$;
do $$ declare id uuid; h int; min_ int := extract(minute from now()); n int; begin
  foreach h in array array[0, 3, 6, 7, 12, 21, 22, 23] loop
    id := pg_temp.couple(3);
    perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false, pg_temp.zone(h), 540);
    insert into public.day_logs (user_id, day, mood) values (id, current_date, 'tired');
    perform pg_temp.ok(public.news_for(id, current_date) ->> 'state' = case when h between 7 and 21 then 'send' else 'night' end, format('%s:00 is treated wrongly', h));
  end loop;
  -- Older apps say no zone.
  perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false);
  perform pg_temp.ok(public.news_for(id, current_date) ->> 'state' = 'send', 'an older app hears nothing');
  perform pg_temp.ok((select count(*) from public.mornings()) = 0, 'an older app is woken');
  perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false, 'Nowhere/Land', 540);
  perform pg_temp.ok((select zone is null from public.partners where user_id = id), 'an unknown place is kept');

  perform public.partner_device(repeat('a', 64), 'fcm', repeat('b', 64), true, pg_temp.zone(8), 8 * 60 + min_ + 20);
  perform pg_temp.ok((select count(*) from public.mornings() m where m.owner = id and m.kind = 'fcm') = 1, 'he is not woken');
  perform pg_temp.ok((select count(*) from public.mornings()) = 0, 'he is woken twice');
  update public.partners set woken = woken - 1;
  perform pg_temp.ok((select count(*) from public.mornings()) = 1, 'he is not woken the next day');
  foreach n in array array[8 * 60 + min_ - 5, 8 * 60 + min_ + 40, null] loop
    update public.partners set woken = null, morning = n;
    perform pg_temp.ok((select count(*) from public.mornings()) = 0, 'he is woken at the wrong time: ' || coalesce(n::text, 'never'));
  end loop;
  perform pg_temp.be('anon');
  begin perform public.mornings(); raise exception 'anybody can ask for the phones'; exception when insufficient_privilege then null; end;
  reset role;
end $$;
