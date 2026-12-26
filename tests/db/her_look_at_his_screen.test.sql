-- "See his screen" shows her exactly what his phone gets, whatever she wrote and whatever she shares. It leaves no trace and says nothing about him.
create function pg_temp.look(p uuid, p_day date default current_date) returns jsonb language plpgsql as $$ declare v jsonb; begin perform pg_temp.be('authenticated', p); v := public.his_screen(p_day); reset role; return v; end $$;
do $$ declare who uuid; v jsonb; how text; was timestamptz := now() - interval '9 days'; d int; begin
  foreach how in array array['nothing written','everything','mood only','kept back','paused','never agreed','pregnant'] loop
    for d in -1 .. 1 loop
      who := pg_temp.couple(19);
      update public.partners set last_seen = was, key_from = now() - interval '40 days' where user_id = who;
      if how <> 'nothing written' then insert into public.day_logs (user_id, day, mood, symptoms, note, flow) values (who, current_date + d, 'tired', '{cramps,flirty}', 'private words', 'heavy'); end if;
      if how = 'mood only' then update public.profiles set shares = '{mood}' where user_id = who; end if;
      if how = 'kept back' then update public.profiles set shares = '{}' where user_id = who; end if;
      if how = 'paused' then update public.profiles set paused = true where user_id = who; end if;
      if how = 'never agreed' then delete from public.consents where user_id = who; end if;
      if how = 'pregnant' then update public.profiles set due_date = current_date + 100, share_pregnancy = true where user_id = who; end if;
      v := pg_temp.look(who, current_date + d);
      perform pg_temp.ok((select last_seen from public.partners where user_id = who) = was, how || ': her look counts as his');
      perform pg_temp.ok(v = pg_temp.his(current_date + d) - 'renew', how || ': she sees something else than he does');
      perform pg_temp.ok(pg_temp.look(who, current_date + d) = v, how || ': it changes once he has looked');
      -- Nothing about him, his phone or his key.
      perform pg_temp.ok((select array_agg(k order by k) from jsonb_object_keys(v) k) = array['expecting','from_her','ideas','mood','name','symptoms','week'], how || ': she gets other fields: ' || v::text);
      perform pg_temp.ok(jsonb_array_length(v -> 'ideas') = 3, how || ': there is no idea');
    end loop;
  end loop;
end $$;
-- Before he has joined it is a rehearsal: what she marks as nice afterwards still counts on his first day.
do $$ declare who uuid := pg_temp.couple(3); code text; v jsonb; begin
  delete from public.partners where user_id = who;
  insert into public.consents (user_id, what, version, given) values (who, 'sharing', '1', true);
  v := pg_temp.look(who);
  perform pg_temp.ok(jsonb_array_length(v -> 'ideas') = 3 and not exists (select 1 from public.told), 'a rehearsal leaves something behind');
  update public.profiles set likes = '{film,gifts}' where user_id = who;
  v := pg_temp.look(who);
  perform pg_temp.be('authenticated', who); code := public.create_invite(); reset role;
  perform pg_temp.ok(public.partner_view(public.redeem_invite(code, 'Tom')) - 'renew' = v, 'his first day isn''t what she saw');
  perform pg_temp.ok((select count(*) from public.told t, unnest(t.ideas) i join public.lines l on l.id = i where l.likes in ('film','gifts')) = 2, 'what she marked doesn''t count on his first day');
end $$;
-- Only her own, and only with a login.
do $$ declare who uuid := pg_temp.couple(3); other uuid := gen_random_uuid(); begin
  insert into auth.users values (other);
  perform pg_temp.ok(pg_temp.look(other) is null, 'someone without a diary sees a screen');
  perform pg_temp.be('anon');
  begin perform public.his_screen(); raise exception 'open without a login'; exception when insufficient_privilege then null; end;
  reset role;
end $$;
