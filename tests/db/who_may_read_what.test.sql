create temp table seen (what text, n bigint); grant all on seen to public;
do $$ declare id uuid := pg_temp.couple(3); begin
  insert into public.day_logs (user_id, day, mood) values (id, current_date, 'happy');
  -- Another woman sees nothing of hers.
  perform pg_temp.be('authenticated', gen_random_uuid());
  perform pg_temp.ok((select count(*) from public.profiles) + (select count(*) from public.periods) + (select count(*) from public.day_logs) + (select count(*) from public.partners) + (select count(*) from public.consents) = 0, 'someone else can read her data');
  reset role;
end $$;
do $$ declare f text; t text; begin
  foreach t in array array['profiles','periods','day_logs','invites','partners','messages','changes','consents','lines','told'] loop
    perform pg_temp.ok(not has_table_privilege('anon', 'public.' || t, 'select, insert, update, delete'), 'without a login one can reach the table ' || t);
  end loop;
  -- Everything a phone without a login may call. A new function has to be added here on purpose.
  select string_agg(p.proname, ',' order by p.proname) into f from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('anon', p.oid, 'execute');
  perform pg_temp.ok(f = 'partner_device,partner_key,partner_leave,partner_view,redeem_invite', 'open without a login: ' || f);
  -- What works for anybody's number is only for the other functions.
  foreach t in array array['what_he_sees(uuid, date)','his_day(uuid, date)','message_for_him(uuid, date)','shown_to_him(uuid)','his_owner(text)'] loop
    perform pg_temp.ok(not has_function_privilege('authenticated', 'public.' || t, 'execute'), 'open with any login: ' || t);
  end loop;
end $$;
