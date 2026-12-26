create function pg_temp.ok(p boolean, what text) returns void language plpgsql as $$ begin if p is not true then raise exception '%', what; end if; end $$;
-- A couple, and she has agreed to share everything that can be shared. Her period began `ago` days ago. His key is always the same here.
create function pg_temp.couple(ago int, l int default 28, p int default 5) returns uuid language plpgsql as $$
declare id uuid := gen_random_uuid(); begin
  delete from auth.users;
  insert into auth.users values (id);
  insert into public.profiles (user_id, name, cycle_length, period_length) values (id, 'Ana', l, p);
  insert into public.periods (user_id, start_date) values (id, current_date - ago);
  insert into public.partners (user_id, token_hash, name) values (id, sha256(convert_to(repeat('a', 64), 'UTF8')), 'Tom');
  insert into public.consents (user_id, what, version, given) values (id, 'sharing', '1', true);
  update public.profiles set shares = array['mood','cramps','bloating','headache','acne','backache','breasts','cravings','nausea','fatigue','insomnia','dizzy','tummy','hot','flirty'] where user_id = id;
  return id;
end $$;
create function pg_temp.his(p_day date default current_date) returns jsonb language sql as $$ select public.partner_view(repeat('a', 64), p_day) $$;
create function pg_temp.be(p_role text, p_id uuid default null) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  execute format('set local role %I', p_role);
end $$;
-- Which situation was this message of his written for? Null: it isn't one of his.
create function pg_temp.about(p text) returns text language sql as $$
  select o.situation from public.lines o join public.lines c on c.situation = o.situation where o.part = 'open' and c.part = 'close' and replace(o.words || ' ' || c.words, '{her}', 'Ana') = p $$;
