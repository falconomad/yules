do $$ declare id uuid := gen_random_uuid(); code text; key1 text; key2 text; begin
  insert into auth.users values (id);
  insert into public.profiles (user_id, name) values (id, 'Ana');
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  perform pg_temp.ok(code ~ '^[A-Z2-9]{5}-[A-Z2-9]{5}$', 'the code looks wrong');
  perform pg_temp.be('anon');
  key1 := public.redeem_invite(lower(code), 'Tom');
  perform pg_temp.ok(char_length(key1) = 64 and public.partner_view(key1) is not null, 'the code does not open anything');
  perform pg_temp.ok(public.redeem_invite(code, 'Eve') is null, 'the code works twice');
  reset role;
  -- An old code
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  perform pg_temp.ok((select expires_at from public.invites) = now() + interval '3 days', 'the code doesn''t last three days');
  update public.invites set expires_at = now() - interval '1 minute';
  perform pg_temp.ok(public.redeem_invite(code, 'Eve') is null, 'a code that has run out works');
  -- Someone new takes the place, and the first key is worth nothing
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  key2 := public.redeem_invite(code, 'Ben');
  perform pg_temp.ok(public.partner_view(key1) is null and public.partner_view(key2) is not null, 'the old key still works');
  -- She removes him
  perform pg_temp.be('authenticated', id); delete from public.partners; reset role;
  perform pg_temp.ok(public.partner_view(key2) is null, 'he can still look after she removed him');
end $$;

-- She sees how long her code is good for, and can cancel it. Nobody else can, and the hash stays hidden.
do $$ declare id uuid := gen_random_uuid(); other uuid := gen_random_uuid(); code text; n int; begin
  delete from auth.users;
  insert into auth.users values (id), (other);
  insert into public.profiles (user_id, name) values (id, 'Ana'), (other, 'Eve');
  perform pg_temp.be('authenticated', id); code := public.create_invite();
  perform pg_temp.ok((select count(expires_at) from public.invites) = 1, 'she can''t see how long her code is good for');
  begin perform code_hash from public.invites; raise exception 'the hash can be read'; exception when insufficient_privilege then null; end;
  begin update public.invites set expires_at = now() + interval '1 year'; raise exception 'a code can be made to last longer'; exception when insufficient_privilege then null; end;
  reset role;
  perform pg_temp.be('authenticated', other);
  perform pg_temp.ok((select count(expires_at) from public.invites) = 0, 'someone else sees her code');
  delete from public.invites where expires_at is not null; get diagnostics n = row_count;
  perform pg_temp.ok(n = 0, 'someone else cancels her code');
  reset role;
  perform pg_temp.be('authenticated', id); delete from public.invites where expires_at is not null; reset role;
  perform pg_temp.ok(public.redeem_invite(code, 'Tom') is null, 'a cancelled code works');
end $$;
