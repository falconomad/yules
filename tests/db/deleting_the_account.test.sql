do $$ declare id uuid := pg_temp.couple(3); left_ bigint; begin
  insert into public.day_logs (user_id, day, mood, note) values (id, current_date, 'happy', 'x');
  insert into public.invites values (id, '\x00', now());
  perform pg_temp.be('authenticated', id); perform public.apply_changes(jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'do', 'log', 'at', 1, 'day', current_date, 'set', '{"flow":"light"}'::jsonb))); perform public.delete_account(); reset role;
  select (select count(*) from auth.users) + (select count(*) from public.profiles) + (select count(*) from public.periods) + (select count(*) from public.day_logs) + (select count(*) from public.invites) + (select count(*) from public.changes) + (select count(*) from public.partners) + (select count(*) from public.consents) into left_;
  perform pg_temp.ok(left_ = 0, 'something is left after deleting the account');
end $$;
