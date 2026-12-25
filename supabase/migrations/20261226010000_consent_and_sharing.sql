-- He sees nothing until she has said yes, and then only what she picked. His key changes by itself and runs out when nobody uses it.

-- What she agreed to, when, and to which version of the text. Rows are only ever added. They go with the account.
create table public.consents (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  what text not null check (what in ('health','sharing')),
  version text not null check (char_length(version) between 1 and 40),
  given boolean not null,
  at timestamptz not null default now()
);
create index consents_by_person on public.consents (user_id, what, id desc);
alter table public.consents enable row level security;
revoke all on public.consents from anon, authenticated;
grant select on public.consents to authenticated;
create policy see on public.consents for select to authenticated using ((select auth.uid()) = user_id);

alter table public.profiles
  add column shares text[] not null default '{mood}'
    check (shares <@ array['mood','cramps','bloating','headache','acne','backache','breasts','cravings','nausea','fatigue','insomnia','dizzy','tummy','hot','flirty']),
  -- He can't tell a pause from a day on which she says nothing.
  add column paused boolean not null default false;

-- Her: says yes or no. With `p_shares` her choice is stored in the same step.
create function public.decide(p_what text, p_version text, p_given boolean, p_shares text[] default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '42501'; end if;
  if p_what = 'sharing' and p_given then
    update public.profiles set shares = coalesce(p_shares, shares), paused = false where user_id = auth.uid();
  end if;
  insert into public.consents (user_id, what, version, given) values (auth.uid(), p_what, p_version, p_given);
end $$;

-- What he may see at this moment. Everything on its way to him has to pass through here. Internal.
create function public.shown_to_him(p_owner uuid) returns text[]
language sql stable set search_path = '' as $$
  select case when not p.paused and coalesce((select c.given from public.consents c where c.user_id = p_owner and c.what = 'sharing' order by c.id desc limit 1), false)
              then p.shares || case when p.share_pregnancy then array['pregnancy'] else '{}' end else '{}' end
    from public.profiles p where p.user_id = p_owner
$$;

-- Her yes is for one person. Once he is gone, the next one needs a new yes.
create function public.partner_gone() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from auth.users where id = old.user_id) then
    insert into public.consents (user_id, what, version, given) values (old.user_id, 'sharing', 'removed', false);
  end if;
  return old;
end $$;
create trigger gone after delete on public.partners for each row execute function public.partner_gone();

-- His key. `next_hash` is a new key his phone has asked for. It takes over when it is used for the first time, so a lost answer locks nobody out.
alter table public.partners
  add column key_from timestamptz not null default now(),
  add column next_hash bytea unique,
  add column old_hash bytea,
  add column old_until timestamptz;
create index partners_by_old_hash on public.partners (old_hash);

-- Whose partner is this? Null: the key is wrong, replaced, removed, or nobody has used it for 90 days. Internal.
create function public.his_owner(p_token text) returns uuid
language plpgsql set search_path = '' as $$
declare h bytea; x public.partners;
begin
  if p_token is null or char_length(p_token) <> 64 then return null; end if;
  h := sha256(convert_to(p_token, 'UTF8'));
  select * into x from public.partners where token_hash = h or next_hash = h or old_hash = h for update;
  if x.user_id is null then return null; end if;
  if x.last_seen < now() - interval '90 days' then
    delete from public.partners where user_id = x.user_id;
    return null;
  end if;
  if x.next_hash = h then
    -- The key before stays good for a moment, for a question that is already on its way.
    update public.partners set last_seen = now(), old_hash = token_hash, old_until = now() + interval '5 minutes', token_hash = h, next_hash = null, key_from = now() where user_id = x.user_id;
  elsif x.token_hash <> h and x.old_until < now() then return null;
  else update public.partners set last_seen = now() where user_id = x.user_id;
  end if;
  return x.user_id;
end $$;

-- Him: his phone makes a new key and tells it here. True: it may use it from now on.
create function public.partner_key(p_token text, p_new text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if p_new is null or p_new !~ '^[0-9a-f]{64}$' or p_new = p_token or public.his_owner(p_token) is null then return false; end if;
  update public.partners set next_hash = sha256(convert_to(p_new, 'UTF8')) where token_hash = sha256(convert_to(p_token, 'UTF8'));
  return found;
end $$;

-- As before, but nothing of the person or phone before him stays.
create or replace function public.redeem_invite(p_code text, p_name text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid;
  token text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  if p_code is null or char_length(p_code) > 40 or coalesce(char_length(btrim(p_name)), 0) not between 1 and 40 then return null; end if;
  delete from public.invites
   where code_hash = sha256(convert_to(regexp_replace(upper(p_code), '[^A-Z0-9]', '', 'g'), 'UTF8')) and expires_at > now()
   returning user_id into owner_id;
  if owner_id is null then return null; end if;
  insert into public.partners (user_id, token_hash, name)
  values (owner_id, sha256(convert_to(token, 'UTF8')), btrim(p_name))
  on conflict (user_id) do update set token_hash = excluded.token_hash, name = excluded.name, joined_at = now(), last_seen = now(), key_from = now(),
    next_hash = null, old_hash = null, old_until = null, push_kind = null, push_token = null, push_hidden = true, told_sign = null, told_at = null;
  return token;
end $$;

create or replace function public.message_for_him(p_owner uuid, p_day date) returns text
language plpgsql stable set search_path = '' as $$
declare
  prof public.profiles; l public.day_logs; may text[] := public.shown_to_him(p_owner); is_flirty boolean; shared boolean; wanted text; allow boolean; n int; line text;
begin
  select * into prof from public.profiles where user_id = p_owner;
  select * into l from public.day_logs where user_id = p_owner and day = p_day;
  is_flirty := 'flirty' = any(may) and coalesce('flirty' = any(l.symptoms), false);
  shared := prof.due_date is not null and 'pregnancy' = any(may);
  wanted := case when is_flirty then 'flirty' when l.mood is not null and 'mood' = any(may) then l.mood when shared then 'expecting' else 'quiet' end;
  allow := is_flirty or (prof.cheeky and not shared);
  select count(*) into n from public.messages m where m.mood = wanted and (allow or not m.cheeky);
  if n = 0 then return null; end if;
  select m.him into line from public.messages m where m.mood = wanted and (allow or not m.cheeky)
   order by m.id offset ((p_day - date '2000-01-01') % n) limit 1;
  return replace(line, '{her}', prof.name);
end $$;

-- The same fields as before, so installed apps keep working. New is `renew`: his key is old enough for a new one.
create or replace function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid := public.his_owner(p_token);
  may text[];
  result jsonb;
begin
  if owner_id is null then return null; end if;
  may := public.shown_to_him(owner_id);
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  -- Only what she reported for today and lets him see leaves this function. What she keeps back looks like something she never wrote.
  -- The apps plan a week of mornings from `week`, so the days ahead are there, but they all say the same.
  select jsonb_build_object('name', p.name,
      'mood', case when 'mood' = any(may) then l.mood end,
      'from_her', l.mood is not null and 'mood' = any(may),
      'symptoms', (select coalesce(jsonb_agg(s order by n), '[]') from unnest(l.symptoms) with ordinality u(s, n) where s = any(may)),
      'expecting', p.due_date is not null and 'pregnancy' = any(may),
      'renew', (select x.key_from < now() - interval '30 days' from public.partners x where x.user_id = owner_id),
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text',
                 case when n = 0 then public.message_for_him(owner_id, p_today) else 'Bo has a small idea for today. Open Yules to see it.' end) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

create or replace function public.news_for(p_owner uuid, p_today date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  x public.partners; l public.day_logs; may text[] := public.shown_to_him(p_owner); sign text;
begin
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  select * into x from public.partners where user_id = p_owner for update;
  if x.user_id is null then return jsonb_build_object('state', 'nobody'); end if;
  if x.push_token is null then return jsonb_build_object('state', 'unreachable'); end if;
  select * into l from public.day_logs where user_id = p_owner and day = p_today;
  if l.mood is null or not coalesce('mood' = any(may), false) then return jsonb_build_object('state', 'nothing'); end if;
  -- Something she keeps back must not ring his phone either.
  sign := p_today || l.mood || array_to_string(array(select s from unnest(l.symptoms) s where s = any(may)), ',');
  if sign = x.told_sign then return jsonb_build_object('state', 'known'); end if;
  if x.told_at > now() - interval '20 seconds' then return jsonb_build_object('state', 'busy'); end if;
  return jsonb_build_object('state', 'send', 'kind', x.push_kind, 'token', x.push_token, 'day', p_today, 'sign', sign,
    'text', case when x.push_hidden then 'Bo has something for you.' else public.message_for_him(p_owner, p_today) end);
end $$;

create or replace function public.partner_device(p_token text, p_kind text, p_push text, p_hidden boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare owner_id uuid := public.his_owner(p_token);
begin
  update public.partners set push_kind = p_kind, push_token = p_push, push_hidden = coalesce(p_hidden, true) where user_id = owner_id;
end $$;
create or replace function public.partner_leave(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
declare owner_id uuid := public.his_owner(p_token);
begin
  delete from public.partners where user_id = owner_id;
end $$;

revoke all on function public.decide(text, text, boolean, text[]), public.shown_to_him(uuid), public.partner_gone(), public.his_owner(text), public.partner_key(text, text) from public, anon, authenticated;
grant execute on function public.decide(text, text, boolean, text[]) to authenticated;
grant execute on function public.partner_key(text, text) to anon, authenticated;
