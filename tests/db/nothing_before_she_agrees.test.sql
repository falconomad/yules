-- He gets nothing until she has said yes, and then only what she picked.
do $$ declare id uuid; quiet jsonb; v jsonb; s text; what text; begin
  id := pg_temp.couple(3);
  perform public.partner_device(repeat('a', 64), 'apns', repeat('b', 64), false);
  quiet := pg_temp.his();
  insert into public.day_logs (user_id, day, mood, symptoms) values (id, current_date, 'tired', '{cramps,nausea,flirty}');
  update public.profiles set due_date = current_date + 100, share_pregnancy = true where user_id = id;

  -- Never asked, said no, taken back, or paused: exactly the same as a day on which she says nothing.
  foreach what in array array['never asked','no','taken back','paused'] loop
    delete from public.consents;
    update public.profiles set paused = what = 'paused' where user_id = id;
    if what in ('taken back','paused') then insert into public.consents (user_id, what, version, given) values (id, 'sharing', '1', true); end if;
    if what in ('no','taken back') then insert into public.consents (user_id, what, version, given) values (id, 'sharing', '1', false); end if;
    perform pg_temp.ok(pg_temp.his() = quiet, what || ': he can tell a difference: ' || pg_temp.his()::text);
    perform pg_temp.ok(public.news_for(id, current_date) = '{"state":"nothing"}', what || ': his phone rings');
  end loop;

  -- She agrees to her mood only. The rest looks as if she had never written it.
  perform pg_temp.be('authenticated', id); perform public.decide('sharing', '1', true, '{mood}'); reset role;
  update public.profiles set share_pregnancy = false where user_id = id;
  v := pg_temp.his();
  perform pg_temp.ok(v ->> 'mood' = 'tired' and v -> 'symptoms' = '[]' and v ->> 'expecting' = 'false', 'he sees more than her mood: ' || v::text);
  perform pg_temp.ok((select mood from public.messages where replace(him, '{her}', 'Ana') = v -> 'week' -> 0 ->> 'text') = 'tired', 'the message gives away what she keeps back');
  perform pg_temp.ok(public.news_for(id, current_date)::text !~ 'cramps|nausea|flirty', 'the instant message knows what she keeps back');

  -- Something she keeps back does not ring his phone a second time.
  perform public.news_told(id, public.news_for(id, current_date) ->> 'sign');
  update public.partners set told_at = now() - interval '1 hour';
  update public.day_logs set symptoms = '{headache}' where user_id = id;
  perform pg_temp.ok(public.news_for(id, current_date) ->> 'state' = 'known', 'his phone rings for something he may not see');

  -- One thing at a time.
  update public.day_logs set symptoms = '{cramps,nausea,flirty}' where user_id = id;
  foreach s in array array['cramps','nausea','flirty'] loop
    update public.profiles set shares = array[s] where user_id = id;
    v := pg_temp.his();
    perform pg_temp.ok(v -> 'mood' = 'null' and v ->> 'from_her' = 'false' and v -> 'symptoms' = jsonb_build_array(s), s || ': he sees something else: ' || v::text);
  end loop;
end $$;

-- A new account shares nothing by itself, and only her mood is proposed.
do $$ declare id uuid := gen_random_uuid(); code text; key_ text; begin
  insert into auth.users values (id);
  -- She can agree before there is a profile.
  perform pg_temp.be('authenticated', id); perform public.decide('health', '1', true); reset role;
  insert into public.profiles (user_id, name) values (id, 'Ana');
  insert into public.day_logs (user_id, day, mood) values (id, current_date, 'happy');
  perform pg_temp.ok((select shares from public.profiles where user_id = id) = '{mood}', 'more than her mood is switched on');
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  key_ := public.redeem_invite(code, 'Tom');
  perform pg_temp.ok(public.partner_view(key_) -> 'mood' = 'null', 'he sees her mood although she never agreed');
  perform pg_temp.be('authenticated', id); perform public.decide('sharing', '1', true, '{mood}'); reset role;
  perform pg_temp.ok(public.partner_view(key_) ->> 'mood' = 'happy', 'he does not see it after she agreed');

  -- The next one needs a new yes.
  perform pg_temp.be('authenticated', id); delete from public.partners; code := public.create_invite(); reset role;
  key_ := public.redeem_invite(code, 'Ben');
  perform pg_temp.ok(public.partner_view(key_) -> 'mood' = 'null', 'her yes to Tom counts for Ben');
end $$;

-- What she agreed to can't be changed afterwards.
do $$ declare id uuid := pg_temp.couple(3); begin
  perform pg_temp.be('authenticated', id);
  perform pg_temp.ok((select count(*) from public.consents) = 1, 'she can not see what she agreed to');
  begin insert into public.consents (user_id, what, version, given) values (id, 'health', '1', true); raise exception 'written directly'; exception when insufficient_privilege then null; end;
  begin update public.consents set given = false; raise exception 'changed afterwards'; exception when insufficient_privilege then null; end;
  begin delete from public.consents; raise exception 'deleted afterwards'; exception when insufficient_privilege then null; end;
  reset role;
end $$;
