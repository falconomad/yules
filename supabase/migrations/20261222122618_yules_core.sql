-- yules: she owns everything, he can only look, and only at mood, symptoms and tips.
create extension if not exists pgcrypto with schema extensions;

create table public.profiles (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  cycle_length int not null default 28 check (cycle_length between 20 and 45),
  period_length int not null default 5 check (period_length between 1 and 10),
  created_at timestamptz not null default now()
);

create table public.periods (
  user_id uuid not null default auth.uid() references public.profiles(user_id) on delete cascade,
  start_date date not null,
  primary key (user_id, start_date)
);

create table public.day_logs (
  user_id uuid not null default auth.uid() references public.profiles(user_id) on delete cascade,
  day date not null,
  mood text not null check (mood in ('happy','energetic','sensitive','irritated','tired')),
  symptoms text[] not null default '{}' check (symptoms <@ array['cramps','bloating','headache','acne','backache']),
  updated_at timestamptz not null default now(),
  primary key (user_id, day)
);

-- Only hashes are kept. A leaked table gives nobody a way in.
create table public.invites (
  user_id uuid primary key references public.profiles(user_id) on delete cascade,
  code_hash bytea not null unique,
  expires_at timestamptz not null
);
create table public.partners (
  user_id uuid primary key references public.profiles(user_id) on delete cascade,
  token_hash bytea not null unique,
  name text not null check (char_length(name) between 1 and 40),
  joined_at timestamptz not null default now(),
  last_seen timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.periods  enable row level security;
alter table public.day_logs enable row level security;
alter table public.invites  enable row level security;
alter table public.partners enable row level security;

revoke all on public.profiles, public.periods, public.day_logs, public.invites, public.partners from anon, authenticated;
grant select, insert, update, delete on public.profiles, public.periods, public.day_logs to authenticated;
-- She may see who is connected and remove him, but never the hashes.
grant select (user_id, name, joined_at, last_seen), delete on public.partners to authenticated;

create policy own on public.profiles for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy own on public.periods  for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy own on public.day_logs for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy see on public.partners for select to authenticated using ((select auth.uid()) = user_id);
create policy remove on public.partners for delete to authenticated using ((select auth.uid()) = user_id);

-- Her: a fresh secret code. Works once, for 24 hours. A new one cancels the old one.
create function public.create_invite() returns text
language plpgsql security definer set search_path = '' as $$
declare
  letters constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- 32, without I O 0 1
  bytes bytea := extensions.gen_random_bytes(10);
  code text := '';
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '42501'; end if;
  for i in 0..9 loop code := code || substr(letters, (get_byte(bytes, i) % 32) + 1, 1); end loop;
  insert into public.invites (user_id, code_hash, expires_at)
  values (auth.uid(), sha256(convert_to(code, 'UTF8')), now() + interval '24 hours')
  on conflict (user_id) do update set code_hash = excluded.code_hash, expires_at = excluded.expires_at;
  return substr(code, 1, 5) || '-' || substr(code, 6, 5);
end $$;

-- Him: swaps the code for a long random key that stays on his phone. Null means the code is wrong, used or too old.
create function public.redeem_invite(p_code text, p_name text) returns text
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
  on conflict (user_id) do update set token_hash = excluded.token_hash, name = excluded.name, joined_at = now(), last_seen = now();
  return token;
end $$;

-- Him: everything he will ever get. It never reads periods or cycle settings, so it cannot leak them.
create function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid;
  result jsonb;
begin
  if p_token is null or char_length(p_token) <> 64 then return null; end if;
  update public.partners set last_seen = now()
   where token_hash = sha256(convert_to(p_token, 'UTF8')) returning user_id into owner_id;
  if owner_id is null then return null; end if;
  -- His phone may be a day ahead or behind the server, but he cannot browse the past.
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  select jsonb_build_object('name', p.name, 'mood', l.mood, 'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb), 'updated_at', l.updated_at)
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

-- Him: he can also leave.
create function public.partner_leave(p_token text) returns void
language sql security definer set search_path = '' as $$
  delete from public.partners where token_hash = sha256(convert_to(p_token, 'UTF8'));
$$;

create function public.touch_log() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end $$;
create trigger touch before update on public.day_logs for each row execute function public.touch_log();

revoke all on function public.create_invite(), public.redeem_invite(text, text), public.partner_view(text, date), public.partner_leave(text), public.touch_log() from public, anon, authenticated;
grant execute on function public.create_invite() to authenticated;
grant execute on function public.redeem_invite(text, text), public.partner_view(text, date), public.partner_leave(text) to anon, authenticated;
