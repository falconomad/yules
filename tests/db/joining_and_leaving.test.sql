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
  update public.invites set expires_at = now() - interval '1 minute';
  perform pg_temp.ok(public.redeem_invite(code, 'Eve') is null, 'a code from yesterday works');
  -- Someone new takes the place, and the first key is worth nothing
  perform pg_temp.be('authenticated', id); code := public.create_invite(); reset role;
  key2 := public.redeem_invite(code, 'Ben');
  perform pg_temp.ok(public.partner_view(key1) is null and public.partner_view(key2) is not null, 'the old key still works');
  -- She removes him
  perform pg_temp.be('authenticated', id); delete from public.partners; reset role;
  perform pg_temp.ok(public.partner_view(key2) is null, 'he can still look after she removed him');
end $$;
