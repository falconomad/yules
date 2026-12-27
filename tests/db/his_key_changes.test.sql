create function pg_temp.key(c text) returns text language sql as $$ select repeat(c, 64) $$;
create function pg_temp.opens(c text) returns boolean language sql as $$ select public.partner_view(repeat(c, 64)) is not null $$;
do $$ declare id uuid := pg_temp.couple(3); code text; begin
  perform pg_temp.ok(not (pg_temp.his() ->> 'renew')::boolean, 'a fresh key should be renewed');
  update public.partners set key_from = now() - interval '31 days';
  perform pg_temp.ok((pg_temp.his() ->> 'renew')::boolean, 'an old key is never renewed');

  perform pg_temp.be('anon');
  perform pg_temp.ok(not public.partner_key(pg_temp.key('9'), pg_temp.key('b')), 'a wrong key brings a new one');
  perform pg_temp.ok(not public.partner_key(pg_temp.key('a'), 'short') and not public.partner_key(pg_temp.key('a'), null) and not public.partner_key(pg_temp.key('a'), pg_temp.key('a')), 'a bad new key is taken');
  perform pg_temp.ok(public.partner_key(pg_temp.key('a'), pg_temp.key('b')), 'the key can not be changed');
  -- The answer got lost: he still has the old one, and asks again with another.
  perform pg_temp.ok(pg_temp.opens('a'), 'a lost answer locks him out');
  perform pg_temp.ok(public.partner_key(pg_temp.key('a'), pg_temp.key('c')), 'he can not try again');
  perform pg_temp.ok(not pg_temp.opens('b'), 'a key that was never used works');
  perform pg_temp.ok(pg_temp.opens('c'), 'the new key does not open anything');
  -- For a moment both work, but the old one can't bring a new one any more.
  perform pg_temp.ok(pg_temp.opens('a') and not public.partner_key(pg_temp.key('a'), pg_temp.key('d')), 'the old key is worth too much or too little');
  reset role;
  perform pg_temp.ok(not (public.partner_view(pg_temp.key('c')) ->> 'renew')::boolean, 'the new key counts as old');
  update public.partners set old_until = now() - interval '1 second';
  perform pg_temp.ok(not pg_temp.opens('a') and pg_temp.opens('c'), 'the old key still works');
  perform public.partner_leave(pg_temp.key('a'));
  perform public.partner_device(pg_temp.key('a'), 'apns', repeat('x', 64), false);
  perform pg_temp.ok((select push_token is null from public.partners where user_id = id), 'the old key can still do something');

  -- Nobody looked for 90 days
  update public.partners set last_seen = now() - interval '89 days';
  perform pg_temp.ok(pg_temp.opens('c'), 'the key runs out too early');
  update public.partners set last_seen = now() - interval '91 days';
  perform pg_temp.ok(not pg_temp.opens('c'), 'an unused key works for ever');
  perform pg_temp.ok(not exists (select 1 from public.partners), 'she still sees him as connected');
end $$;
-- A new person gets nothing of the one before: no key, and no news on the old phone.
do $$ declare id uuid := pg_temp.couple(3); code text; begin
  perform public.partner_device(pg_temp.key('a'), 'apns', repeat('x', 64), false);
  perform public.partner_key(pg_temp.key('a'), pg_temp.key('b'));
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  perform public.redeem_invite(code, 'Ben');
  perform pg_temp.ok(not pg_temp.opens('a') and not pg_temp.opens('b'), 'a key from before still works');
  perform pg_temp.ok((select push_token is null and push_hidden from public.partners where user_id = id), 'her news goes to the phone of the one before');
end $$;
