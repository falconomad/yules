-- A better quiet day, a code that lasts three days and can be cancelled, and her look at his screen.

-- Ideas for a day that is nothing but a day. A third are for the two of them, a third are everyday kindness, a third are for himself.
-- Besides the rules for every line: none of them may hint that she has said nothing.
insert into public.lines (part, situation, cheeky, likes, words) values
  ('idea', 'quiet', false, null, 'Put on a song from your early days together.'),
  ('idea', 'quiet', false, null, 'Ask her something you’ve never asked before.'),
  ('idea', 'quiet', false, null, 'Look for something the two of you could do this weekend. It’s only a suggestion.'),
  ('idea', 'quiet', false, null, 'Find a photo of the two of you that you like, and show her.'),
  ('idea', 'quiet', false, null, 'Refill whatever is nearly empty at home.'),
  ('idea', 'quiet', false, null, 'Do the little job you both keep walking past.'),
  ('idea', 'quiet', false, null, 'Leave her the last piece of something good.'),
  ('idea', 'quiet', false, null, 'Charge her phone along with yours tonight.'),
  ('idea', 'quiet', false, null, 'Call the friend you keep meaning to call.'),
  ('idea', 'quiet', false, null, 'Take twenty minutes for something you enjoy.'),
  ('idea', 'quiet', false, null, 'Go to bed half an hour earlier tonight. Tomorrow will thank you.'),
  ('idea', 'quiet', false, null, 'Get some fresh air today, even if it’s only around the block.');

-- As before, but the code lasts three days: he may need an evening to install Yules.
create or replace function public.create_invite() returns text
language plpgsql security definer set search_path = '' as $$
declare
  letters constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- 32, without I O 0 1
  bytes bytea := extensions.gen_random_bytes(10);
  code text := '';
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '42501'; end if;
  for i in 0..9 loop code := code || substr(letters, (get_byte(bytes, i) % 32) + 1, 1); end loop;
  insert into public.invites (user_id, code_hash, expires_at)
  values (auth.uid(), sha256(convert_to(code, 'UTF8')), now() + interval '72 hours')
  on conflict (user_id) do update set code_hash = excluded.code_hash, expires_at = excluded.expires_at;
  return substr(code, 1, 5) || '-' || substr(code, 6, 5);
end $$;

-- She may see how long her code is good for, and cancel it. Never the hash.
grant select (user_id, expires_at), delete on public.invites to authenticated;
create policy see on public.invites for select to authenticated using ((select auth.uid()) = user_id);
create policy cancel on public.invites for delete to authenticated using ((select auth.uid()) = user_id);

-- Everything his phone shows for a day. His phone and her look at his screen both get it from here, so the two can't differ. Internal.
create function public.what_he_sees(p_owner uuid, p_today date) returns jsonb
language plpgsql set search_path = '' as $$
declare
  may text[] := public.shown_to_him(p_owner); line text; t public.told;
  result jsonb;
begin
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  line := public.message_for_him(p_owner, p_today);
  t := public.his_day(p_owner, p_today);
  -- Only what she reported for today and lets him see leaves this function. What she keeps back looks like something she never wrote.
  -- The apps plan a week of mornings from `week`, so the days ahead are there, but they all say the same.
  select jsonb_build_object('name', p.name,
      'mood', case when 'mood' = any(may) then l.mood end,
      'from_her', l.mood is not null and 'mood' = any(may),
      'symptoms', (select coalesce(jsonb_agg(s order by n), '[]') from unnest(l.symptoms) with ordinality u(s, n) where s = any(may)),
      'expecting', p.due_date is not null and 'pregnancy' = any(may),
      'ideas', (select coalesce(jsonb_agg(i.words order by u.n), '[]') from unnest(t.ideas) with ordinality u(id, n) join public.lines i on i.id = u.id),
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text',
                 case when n = 0 then line else 'Bo has a small idea for today. Open Yules to see it.' end) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = p_owner;
  return result;
end $$;

-- The same answer as before.
create or replace function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare owner_id uuid := public.his_owner(p_token);
begin
  if owner_id is null then return null; end if;
  return public.what_he_sees(owner_id, p_today)
      || jsonb_build_object('renew', (select x.key_from < now() - interval '30 days' from public.partners x where x.user_id = owner_id));
end $$;

-- Her: what his phone shows today. It counts as nobody's visit, and it says nothing about him: not whether he has looked, and not what he did.
create function public.his_screen(p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); is_there boolean; result jsonb;
begin
  if me is null then raise exception 'not signed in' using errcode = '42501'; end if;
  -- One after the other with his phone, so that both get the same choice.
  perform 1 from public.partners where user_id = me for update;
  is_there := found;
  if not is_there then
    perform 1 from public.profiles where user_id = me for update;
    if not found then return null; end if;
  end if;
  result := public.what_he_sees(me, p_today);
  -- Before he has joined, this was only a rehearsal. What she still marks as nice has to count on his first day.
  if not is_there then delete from public.told where user_id = me; end if;
  return result;
end $$;

revoke all on function public.what_he_sees(uuid, date), public.his_screen(date) from public, anon, authenticated;
grant execute on function public.his_screen(date) to authenticated;
