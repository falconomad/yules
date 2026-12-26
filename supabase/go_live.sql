-- All four waiting updates in one step: either everything goes in, or nothing. Made from supabase/migrations, only for pasting into the SQL editor once.
begin;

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

-- How she may feel is now worked out on her phone, from her own entries. The server only knows what she said.

-- Her message for a day: it fits what she reported. If she said nothing, it is one that fits any day.
create or replace function public.message_for(p_owner uuid, p_today date) returns public.messages
language plpgsql stable set search_path = '' as $$
declare
  wanted text; allow boolean; is_flirty boolean; n int; pick public.messages; prof public.profiles; l public.day_logs;
begin
  select * into prof from public.profiles where user_id = p_owner;
  select * into l from public.day_logs where user_id = p_owner and day = p_today;
  is_flirty := coalesce('flirty' = any(l.symptoms), false);
  wanted := case when is_flirty then 'flirty' when l.mood is not null then l.mood when prof.due_date is not null then 'expecting' else 'quiet' end;
  allow := is_flirty or (prof.cheeky and prof.due_date is null);
  select count(*) into n from public.messages m where m.mood = wanted and (allow or not m.cheeky);
  if n = 0 then return null; end if;
  select m.* into pick from public.messages m where m.mood = wanted and (allow or not m.cheeky)
   order by m.id offset ((p_today - date '2000-01-01') % n) limit 1;
  pick.her := replace(pick.her, '{him}', coalesce((select x.name from public.partners x where x.user_id = p_owner), 'your person'));
  pick.him := replace(pick.him, '{her}', prof.name);
  return pick;
end $$;

create or replace function public.my_week(p_today date default current_date) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('day', d, 'text', m.her, 'mood', l.mood, 'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb)) order by d), '[]'::jsonb)
    from public.profiles p
   cross join lateral (select least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1) + n as d from generate_series(0, 13) n) days
    left join public.day_logs l on l.user_id = p.user_id and l.day = d
   cross join lateral public.message_for(p.user_id, d) m
   where p.user_id = auth.uid()
$$;

drop function public.mood_on(uuid, date);
drop function public.expected_mood(int, int, int);

-- His day: messages in small parts, ideas that fit what she likes, a push in the morning, and silence at night.

-- What she likes. She marks it, and it only decides which small ideas he gets.
alter table public.profiles add column likes text[] not null default '{}'
  check (likes <@ array['tea','quiet','walk','space','food','hugs','help','words','film','gifts']);

-- A message is an opening and a closing that fit the same situation. An idea fits something she likes, or a situation.
-- Rules for every line: suggest, never order. Never explain her by her cycle. Always leave room for a no.
create table public.lines (
  id int generated always as identity primary key,
  part text not null check (part in ('open','close','idea')),
  situation text check (situation in ('quiet','happy','energetic','calm','sensitive','irritated','tired','flirty','expecting')),
  cheeky boolean not null default false,
  likes text,
  words text not null unique
);
alter table public.lines enable row level security;
revoke all on public.lines from anon, authenticated;

insert into public.lines (part, situation, cheeky, likes, words) values
  ('open', 'quiet', false, null, 'A good day for something small.'),
  ('open', 'quiet', false, null, 'No plan needed today.'),
  ('open', 'quiet', false, null, 'Small things count double.'),
  ('open', 'quiet', false, null, 'Nothing fancy today.'),
  ('open', 'quiet', false, null, 'Here’s a thought for today.'),
  ('open', 'quiet', false, null, 'An ordinary day has its charm.'),
  ('open', 'quiet', false, null, 'Bo is in a helpful mood.'),
  ('open', 'quiet', false, null, 'Today is a blank page.'),
  ('open', 'quiet', false, null, 'Little and kind is plenty.'),
  ('close', 'quiet', false, null, 'Ask about the best part of her day, and then one more question.'),
  ('close', 'quiet', false, null, 'A photo of something that made you smile is a nice thing to send.'),
  ('close', 'quiet', false, null, 'One small job at home, done without announcing it, is lovely.'),
  ('close', 'quiet', false, null, 'You could tell her one thing you like about living life with her.'),
  ('close', 'quiet', false, null, 'Maybe put your own phone away for dinner.'),
  ('close', 'quiet', false, null, 'A song you both like goes well with tidying up.'),
  ('close', 'quiet', false, null, 'Something she did this week may deserve a thank you.'),
  ('close', 'quiet', false, null, 'You could suggest something for the weekend. If it’s a no, that’s fine too.'),
  ('open', 'happy', false, null, '{her} says today is a happy one.'),
  ('open', 'happy', false, null, '{her} is in a good mood, and says so.'),
  ('open', 'happy', false, null, 'Good news: {her} feels happy today.'),
  ('open', 'happy', false, null, '{her} picked the happy face today.'),
  ('open', 'happy', false, null, 'Happy is the word from {her} today.'),
  ('open', 'happy', false, null, '{her} has sunshine today.'),
  ('open', 'happy', false, null, '{her} is having a good day.'),
  ('open', 'happy', false, null, 'A smile was reported by {her}.'),
  ('close', 'happy', false, null, 'Ask what made it good.'),
  ('close', 'happy', false, null, 'Tell her it suits her.'),
  ('close', 'happy', false, null, 'Share something good of your own.'),
  ('close', 'happy', false, null, 'A small plan for tonight could be fun, if she feels like it.'),
  ('close', 'happy', false, null, 'Enjoy it with her. Nothing to fix.'),
  ('close', 'happy', false, null, 'Say out loud that you’re glad.'),
  ('close', 'happy', false, null, 'A real compliment fits nicely here.'),
  ('close', 'happy', false, null, 'Put on a song you both like.'),
  ('close', 'happy', false, null, 'Wear the nice shirt. You know the one.'),
  ('close', 'happy', true, null, 'Flirt a little. You already know her coffee order.'),
  ('open', 'energetic', false, null, '{her} is buzzing today.'),
  ('open', 'energetic', false, null, '{her} says there’s energy to spare.'),
  ('open', 'energetic', false, null, 'Lots of energy for {her} today.'),
  ('open', 'energetic', false, null, '{her} picked the buzzing face.'),
  ('open', 'energetic', false, null, 'Fully charged: that’s {her} today.'),
  ('open', 'energetic', false, null, '{her} is full of beans, and says so.'),
  ('open', 'energetic', false, null, 'Today {her} feels like doing things.'),
  ('open', 'energetic', false, null, 'Big energy from {her} today.'),
  ('close', 'energetic', false, null, 'Ask what she’d love to do with it.'),
  ('close', 'energetic', false, null, 'You could offer to join in.'),
  ('close', 'energetic', false, null, 'A walk or a dance might be fun. Her call.'),
  ('close', 'energetic', false, null, 'Say “tell me more” to her ideas, and mean it.'),
  ('close', 'energetic', false, null, 'Cheer her on.'),
  ('close', 'energetic', false, null, 'If she has a plan, ask how you can help.'),
  ('close', 'energetic', false, null, 'Keep up if you can. Applaud if you can’t.'),
  ('close', 'energetic', false, null, 'Suggest something new, and let her pick.'),
  ('close', 'energetic', false, null, 'Stretch first.'),
  ('close', 'energetic', true, null, 'The kitchen makes a fine dance floor. Bad moves score higher.'),
  ('open', 'calm', false, null, '{her} is feeling mellow today.'),
  ('open', 'calm', false, null, 'Slow and easy: {her} says it’s a calm day.'),
  ('open', 'calm', false, null, '{her} picked the mellow face.'),
  ('open', 'calm', false, null, 'A calm day for {her}.'),
  ('open', 'calm', false, null, '{her} is taking it easy today.'),
  ('open', 'calm', false, null, 'Soft and slow, says {her}.'),
  ('open', 'calm', false, null, 'All calm, reports {her}.'),
  ('open', 'calm', false, null, '{her} is in no hurry today.'),
  ('close', 'calm', false, null, 'Quiet company may be just right.'),
  ('close', 'calm', false, null, 'Ask if she’d like something warm to drink.'),
  ('close', 'calm', false, null, 'You could keep the evening free of plans.'),
  ('close', 'calm', false, null, 'A film and a blanket might go down well.'),
  ('close', 'calm', false, null, 'Match her pace. It’s a nice one.'),
  ('close', 'calm', false, null, 'Something simple for dinner would fit.'),
  ('close', 'calm', false, null, 'Ask what would make the evening cosy.'),
  ('close', 'calm', false, null, 'No need to fill the silence.'),
  ('close', 'calm', false, null, 'The dress code tonight could be blanket.'),
  ('close', 'calm', true, null, 'Offer a back rub, a real one. If she’d rather not, more tea for both.'),
  ('open', 'sensitive', false, null, '{her} is feeling tender today.'),
  ('open', 'sensitive', false, null, '{her} says things land a bit deeper today.'),
  ('open', 'sensitive', false, null, 'Soft day: {her} picked the tender face.'),
  ('open', 'sensitive', false, null, '{her} feels a little tender, and trusts you with that.'),
  ('open', 'sensitive', false, null, 'Tender is the word from {her} today.'),
  ('open', 'sensitive', false, null, '{her} could do with some gentleness today.'),
  ('open', 'sensitive', false, null, 'A tender day for {her}.'),
  ('open', 'sensitive', false, null, '{her} is wearing her heart on her sleeve today.'),
  ('close', 'sensitive', false, null, 'Ask: “Do you want ideas or a hug?” Either answer is good.'),
  ('close', 'sensitive', false, null, 'Listening is plenty. Nothing needs solving.'),
  ('close', 'sensitive', false, null, 'You could tell her one thing you love about her.'),
  ('close', 'sensitive', false, null, 'Be nearby, and let her choose how near.'),
  ('close', 'sensitive', false, null, '“That sounds hard” is a good sentence.'),
  ('close', 'sensitive', false, null, 'A kind note might be nice to find.'),
  ('close', 'sensitive', false, null, 'Take your time with her today.'),
  ('close', 'sensitive', false, null, 'Ask what would feel good right now.'),
  ('close', 'sensitive', false, null, 'Bring tissues in case there’s a good advert.'),
  ('close', 'sensitive', true, null, 'Big spoon is a fine job, if she’s hiring.'),
  ('open', 'irritated', false, null, '{her} is feeling grumpy today, and says so.'),
  ('open', 'irritated', false, null, '{her} picked the grumpy face today.'),
  ('open', 'irritated', false, null, 'It’s a grumpy day for {her}.'),
  ('open', 'irritated', false, null, '{her} has had enough of today already.'),
  ('open', 'irritated', false, null, 'Today is testing {her}’s patience.'),
  ('open', 'irritated', false, null, 'Grumpy, reports {her}. Fair enough.'),
  ('open', 'irritated', false, null, '{her} says today is annoying.'),
  ('open', 'irritated', false, null, 'Some days are like that, says {her}.'),
  ('close', 'irritated', false, null, 'Ask if she wants to tell you about it, or would rather not.'),
  ('close', 'irritated', false, null, 'Some space might be welcome. Ask her.'),
  ('close', 'irritated', false, null, 'You could take one chore off the day, quietly.'),
  ('close', 'irritated', false, null, 'Being on her side is enough.'),
  ('close', 'irritated', false, null, 'No need to cheer her up. Just be kind.'),
  ('close', 'irritated', false, null, 'Something nice to eat rarely hurts.'),
  ('close', 'irritated', false, null, 'It’s all right to simply agree that it’s annoying.'),
  ('close', 'irritated', false, null, 'Give it time, and be easy to be around.'),
  ('close', 'irritated', false, null, 'Offer a biscuit. It’s a classic.'),
  ('close', 'irritated', true, null, 'The sexiest thing in the house could be an empty sink.'),
  ('open', 'tired', false, null, '{her} is tired today.'),
  ('open', 'tired', false, null, '{her} says the battery is low.'),
  ('open', 'tired', false, null, 'Low energy for {her} today.'),
  ('open', 'tired', false, null, '{her} picked the sleepy face.'),
  ('open', 'tired', false, null, 'A tired day for {her}.'),
  ('open', 'tired', false, null, '{her} could use a rest today.'),
  ('open', 'tired', false, null, 'Yawns reported by {her}.'),
  ('open', 'tired', false, null, '{her} would quite like a nap today.'),
  ('close', 'tired', false, null, 'You could take over dinner. Ordering counts.'),
  ('close', 'tired', false, null, 'Ask which job you can take off her list.'),
  ('close', 'tired', false, null, 'A quiet evening might be welcome.'),
  ('close', 'tired', false, null, 'A hot drink and a blanket are a good start.'),
  ('close', 'tired', false, null, 'Keep it short and sweet tonight.'),
  ('close', 'tired', false, null, 'If she wants an early night, help make it easy.'),
  ('close', 'tired', false, null, 'Let the day be small.'),
  ('close', 'tired', false, null, 'Ask if she’d like company or a nap.'),
  ('close', 'tired', false, null, 'You’re the charger today. Tea counts as electricity.'),
  ('close', 'tired', true, null, 'In bed by nine, to sleep. Warm feet are a love language.'),
  ('open', 'flirty', false, null, '{her} is feeling flirty, and wanted you to know.'),
  ('open', 'flirty', false, null, '{her} sent you a wink.'),
  ('open', 'flirty', false, null, 'A flirty signal from {her}.'),
  ('open', 'flirty', false, null, '{her} says she’s feeling flirty today.'),
  ('open', 'flirty', false, null, 'News from {her}: flirty.'),
  ('open', 'flirty', false, null, '{her} picked the flirty face for you.'),
  ('open', 'flirty', false, null, 'A certain look from {her}, in app form.'),
  ('open', 'flirty', false, null, '{her} is in a flirty mood.'),
  ('close', 'flirty', false, null, 'Be charming, and let her set the pace.'),
  ('close', 'flirty', false, null, 'Phone down, eyes up.'),
  ('close', 'flirty', false, null, 'A compliment would land well now.'),
  ('close', 'flirty', false, null, 'Write something nice back.'),
  ('close', 'flirty', false, null, 'She can change her mind at any time, and so can you.'),
  ('close', 'flirty', false, null, 'Ask what she has in mind.'),
  ('close', 'flirty', false, null, 'Take it slowly and enjoy it.'),
  ('close', 'flirty', false, null, 'Smile. You’ve been picked.'),
  ('close', 'flirty', true, null, 'Check the drawer, then check with her.'),
  ('open', 'expecting', false, null, '{her} is growing a person.'),
  ('open', 'expecting', false, null, 'Two to look after today: {her} and the little one.'),
  ('open', 'expecting', false, null, '{her} is doing something enormous on an ordinary day.'),
  ('open', 'expecting', false, null, 'The team is growing, thanks to {her}.'),
  ('open', 'expecting', false, null, 'Another day closer to meeting someone new.'),
  ('open', 'expecting', false, null, '{her} is carrying a lot, quite literally.'),
  ('open', 'expecting', false, null, 'Somebody small is on the way, and {her} is doing the work.'),
  ('open', 'expecting', false, null, 'Big things take time, and {her} is on it.'),
  ('close', 'expecting', false, null, 'Ask what would make today easier.'),
  ('close', 'expecting', false, null, 'You could carry the shopping.'),
  ('close', 'expecting', false, null, 'A foot rub is worth offering.'),
  ('close', 'expecting', false, null, 'Ask how she slept.'),
  ('close', 'expecting', false, null, 'Tell her she’s doing brilliantly.'),
  ('close', 'expecting', false, null, 'Guard her nap if she wants one.'),
  ('close', 'expecting', false, null, 'Ask which snacks are good today. It may have changed.'),
  ('close', 'expecting', false, null, 'Ask if she’d like company at the next appointment.'),
  ('close', 'expecting', false, null, 'Restock the snacks anyway.'),
  ('idea', null, false, 'tea', 'Make her favourite hot drink and bring it to her.'),
  ('idea', null, false, 'tea', 'Ask if she’d like a cup of tea before you make your own.'),
  ('idea', null, false, 'tea', 'Warm up her mug first. It’s a small thing people notice.'),
  ('idea', null, false, 'tea', 'Find a new tea or cocoa to try together.'),
  ('idea', null, false, 'tea', 'Bring her something to drink while she’s busy.'),
  ('idea', null, false, 'quiet', 'Give her an hour with nothing to answer.'),
  ('idea', null, false, 'quiet', 'Keep the evening quiet, and ask if that’s nice.'),
  ('idea', null, false, 'quiet', 'Take care of the calls and the doorbell for a while.'),
  ('idea', null, false, 'quiet', 'Turn the volume of the house down tonight.'),
  ('idea', null, false, 'quiet', 'Sit together without filling the silence.'),
  ('idea', null, false, 'walk', 'Suggest a short walk. If it’s a no, the offer still counts.'),
  ('idea', null, false, 'walk', 'Ask if she’d like some fresh air after dinner.'),
  ('idea', null, false, 'walk', 'Find a street you’ve never walked down together, for whenever she likes.'),
  ('idea', null, false, 'walk', 'Offer to come along on her next errand on foot.'),
  ('idea', null, false, 'walk', 'Plan a walk with something warm to drink on the way.'),
  ('idea', null, false, 'space', 'Give her an hour that’s only hers. No questions after.'),
  ('idea', null, false, 'space', 'Make plans of your own tonight, so she has the place to herself. Ask first.'),
  ('idea', null, false, 'space', 'Ask if she’d like some time alone, and be fine with any answer.'),
  ('idea', null, false, 'space', 'Let her have the good room this evening.'),
  ('idea', null, false, 'space', 'Take over whatever is next, so she can close the door for a bit.'),
  ('idea', null, false, 'food', 'Bring home a snack she loves.'),
  ('idea', null, false, 'food', 'Offer to cook tonight. Something simple is great.'),
  ('idea', null, false, 'food', 'Ask what she’s hungry for, once, and then get it.'),
  ('idea', null, false, 'food', 'Cut up some fruit and leave it where she’ll see it.'),
  ('idea', null, false, 'food', 'Order from her favourite place, if she feels like it.'),
  ('idea', null, false, 'hugs', 'Offer a long hug, the kind without a timer.'),
  ('idea', null, false, 'hugs', 'Ask if she’d like to be held for a bit.'),
  ('idea', null, false, 'hugs', 'Sit close tonight, if she likes.'),
  ('idea', null, false, 'hugs', 'Offer a back rub. A no is fine too.'),
  ('idea', null, false, 'hugs', 'Hug her hello before you put your bag down, if she’s in the mood.'),
  ('idea', null, false, 'help', 'Do one chore, and don’t mention it.'),
  ('idea', null, false, 'help', 'Ask which job on her list you can take.'),
  ('idea', null, false, 'help', 'Get tomorrow’s annoying little thing done tonight.'),
  ('idea', null, false, 'help', 'Clear the kitchen before she thinks of it.'),
  ('idea', null, false, 'help', 'Take one thing off the shared list for good.'),
  ('idea', null, false, 'words', 'Tell her one thing you admire about her.'),
  ('idea', null, false, 'words', 'Leave a short note where she’ll find it.'),
  ('idea', null, false, 'words', 'Thank her for something nobody noticed this week.'),
  ('idea', null, false, 'words', 'Send her a message that needs no reply.'),
  ('idea', null, false, 'words', 'Tell her about a moment with her you still like to think of.'),
  ('idea', null, false, 'film', 'Let her pick the film tonight, and really watch it.'),
  ('idea', null, false, 'film', 'Line up the next episode of her favourite show.'),
  ('idea', null, false, 'film', 'Make the sofa cosy and ask if she’d like to join.'),
  ('idea', null, false, 'film', 'Find a film from the year you met.'),
  ('idea', null, false, 'film', 'Offer to watch the one she’s been suggesting for ages.'),
  ('idea', null, false, 'gifts', 'Bring home something tiny, just because.'),
  ('idea', null, false, 'gifts', 'Pick up a flower or two on the way.'),
  ('idea', null, false, 'gifts', 'Print a photo of the two of you.'),
  ('idea', null, false, 'gifts', 'Find her favourite sweets.'),
  ('idea', null, false, 'gifts', 'Put something small in her bag for her to find.'),
  ('idea', 'happy', false, null, 'Plan something small together for tonight, if she likes.'),
  ('idea', 'happy', false, null, 'Take a photo of the two of you today.'),
  ('idea', 'energetic', false, null, 'Say yes to one of her ideas today.'),
  ('idea', 'energetic', false, null, 'Ask her to teach you something she’s good at.'),
  ('idea', 'sensitive', false, null, 'Ask how she really is, and just listen.'),
  ('idea', 'sensitive', false, null, 'Write her three nice sentences. Paper is allowed.'),
  ('idea', 'irritated', false, null, 'Do one annoying thing for her, so she doesn’t have to.'),
  ('idea', 'irritated', false, null, 'Ask if she’d like to vent. Then only nod.'),
  ('idea', 'tired', false, null, 'Take over dinner tonight. Toast with effort counts.'),
  ('idea', 'tired', false, null, 'Offer to handle tomorrow morning.'),
  ('idea', 'calm', false, null, 'Light a candle and leave the evening empty.'),
  ('idea', 'calm', false, null, 'Read next to each other for half an hour.'),
  ('idea', 'flirty', false, null, 'Write her a message in full sentences. No thumbs up.'),
  ('idea', 'flirty', false, null, 'Put your phone in another room tonight.'),
  ('idea', 'expecting', false, null, 'Offer a foot rub, no timer.'),
  ('idea', 'expecting', false, null, 'Ask her about names, or about anything but names.');

-- What he was told on a day, so that nothing comes back within 60 days. Only numbers of lines, gone after 61 days.
create table public.told (
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  day date not null,
  situation text not null,
  open int not null references public.lines(id) on delete cascade,
  close int not null references public.lines(id) on delete cascade,
  ideas int[] not null,
  primary key (user_id, day, situation)
);
alter table public.told enable row level security;
revoke all on public.told from anon, authenticated;
create function public.forget_told() returns trigger language plpgsql security definer set search_path = '' as $$
begin delete from public.told where user_id = old.user_id; return null; end $$;
create trigger forget_told after delete on public.partners for each row execute function public.forget_told();

-- What he gets on a day: chosen once for each situation, and then it stays. Internal.
-- It may only use what he is allowed to see. Whatever she keeps back must lead to the same choice as saying nothing.
create function public.his_day(p_owner uuid, p_day date) returns public.told
language plpgsql set search_path = '' as $$
declare
  prof public.profiles; l public.day_logs; may text[] := public.shown_to_him(p_owner);
  is_flirty boolean; shared boolean; wanted text; allow boolean; t public.told;
begin
  select * into prof from public.profiles where user_id = p_owner;
  select * into l from public.day_logs where user_id = p_owner and day = p_day;
  is_flirty := 'flirty' = any(may) and coalesce('flirty' = any(l.symptoms), false);
  shared := prof.due_date is not null and 'pregnancy' = any(may);
  wanted := case when is_flirty then 'flirty' when l.mood is not null and 'mood' = any(may) then l.mood when shared then 'expecting' else 'quiet' end;
  select * into t from public.told x where x.user_id = p_owner and x.day = p_day and x.situation = wanted;
  if found then return t; end if;
  delete from public.told x where x.user_id = p_owner and x.day < current_date - 61;
  allow := is_flirty or (prof.cheeky and not shared);
  t.user_id := p_owner; t.day := p_day; t.situation := wanted;
  -- The pair that was away longest, never one from the last 60 days. The mixing depends on the day alone, not on her.
  select o.id, c.id into t.open, t.close
    from public.lines o join public.lines c on c.part = 'close' and c.situation = wanted and (allow or not c.cheeky)
   where o.part = 'open' and o.situation = wanted and (allow or not o.cheeky)
     and not exists (select 1 from public.told x where x.user_id = p_owner and x.open = o.id and x.close = c.id and x.day <> p_day and x.day > p_day - 60)
   order by (select max(x.day) from public.told x where x.user_id = p_owner and x.open = o.id) nulls first,
            (select max(x.day) from public.told x where x.user_id = p_owner and x.close = c.id) nulls first, md5(p_day::text || o.id), md5(p_day::text || c.id)
   limit 1;
  if t.open is null then return null; end if;
  -- Three ideas: one for how she feels, if she said so, and the rest from what she likes. If she marked nothing, any of them.
  with fits as (
    select i.id, i.situation, (select max(x.day) from public.told x where x.user_id = p_owner and i.id = any(x.ideas)) as last_, md5(p_day::text || i.id) as mix,
           row_number() over (partition by coalesce(i.likes, 'situation') order by (select max(x.day) from public.told x where x.user_id = p_owner and i.id = any(x.ideas)) nulls first, md5(p_day::text || i.id)) as turn
      from public.lines i
     where i.part = 'idea' and (i.situation = wanted or (i.likes is not null and (cardinality(prof.likes) = 0 or i.likes = any(prof.likes))))
       and not (i.likes is not null and ((i.likes = 'walk' and wanted in ('tired')) or (i.likes = 'hugs' and wanted in ('irritated')) or (i.likes = 'space' and wanted in ('flirty')) or (i.likes = 'quiet' and wanted in ('energetic','flirty')))))
  select coalesce(array_agg(f.id order by f.n), '{}') into t.ideas
    from (select id, row_number() over (order by turn, last_ nulls first, situation nulls last, mix) as n from fits) f where f.n <= 3;
  insert into public.told select t.*;
  return t;
end $$;

create or replace function public.message_for_him(p_owner uuid, p_day date) returns text
language plpgsql volatile set search_path = '' as $$
declare t public.told := public.his_day(p_owner, p_day); her text; line text;
begin
  select name into her from public.profiles where user_id = p_owner;
  select o.words || ' ' || c.words into line from public.lines o, public.lines c where o.id = t.open and c.id = t.close;
  -- The old neutral messages are the way back.
  if line is null then select m.him into line from public.messages m where m.mood = 'quiet' order by m.id offset (p_day - date '2000-01-01') % (select count(*) from public.messages where mood = 'quiet') limit 1; end if;
  return replace(line, '{her}', her);
end $$;

-- As before. New is `ideas`: up to three small missions for today.
create or replace function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid := public.his_owner(p_token);
  may text[]; line text; t public.told;
  result jsonb;
begin
  if owner_id is null then return null; end if;
  may := public.shown_to_him(owner_id);
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  line := public.message_for_him(owner_id, p_today);
  t := public.his_day(owner_id, p_today);
  -- Only what she reported for today and lets him see leaves this function. What she keeps back looks like something she never wrote.
  -- The apps plan a week of mornings from `week`, so the days ahead are there, but they all say the same.
  select jsonb_build_object('name', p.name,
      'mood', case when 'mood' = any(may) then l.mood end,
      'from_her', l.mood is not null and 'mood' = any(may),
      'symptoms', (select coalesce(jsonb_agg(s order by n), '[]') from unnest(l.symptoms) with ordinality u(s, n) where s = any(may)),
      'expecting', p.due_date is not null and 'pregnancy' = any(may),
      'renew', (select x.key_from < now() - interval '30 days' from public.partners x where x.user_id = owner_id),
      'ideas', (select coalesce(jsonb_agg(i.words order by u.n), '[]') from unnest(t.ideas) with ordinality u(id, n) join public.lines i on i.id = u.id),
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text',
                 case when n = 0 then line else 'Bo has a small idea for today. Open Yules to see it.' end) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

-- When his morning is, and where. Older apps don't say it, and then nothing changes for them.
alter table public.partners add column zone text, add column morning smallint check (morning between 0 and 1439), add column woken date;
drop function public.partner_device(text, text, text, boolean);
create function public.partner_device(p_token text, p_kind text, p_push text, p_hidden boolean, p_zone text default null, p_morning int default null) returns void
language plpgsql security definer set search_path = '' as $$
declare owner_id uuid := public.his_owner(p_token);
begin
  if not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = p_zone) then p_zone := null; end if;
  update public.partners set push_kind = p_kind, push_token = p_push, push_hidden = coalesce(p_hidden, true), zone = p_zone,
         morning = case when p_morning between 0 and 1439 then p_morning end where user_id = owner_id;
end $$;

-- As before, but nothing rings at night, from 22:00 to 7:00 where he is. His phone finds it in the morning.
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
  if x.zone is not null and extract(hour from now() at time zone x.zone) not between 7 and 21 then return jsonb_build_object('state', 'night'); end if;
  if x.told_at > now() - interval '20 seconds' then return jsonb_build_object('state', 'busy'); end if;
  return jsonb_build_object('state', 'send', 'kind', x.push_kind, 'token', x.push_token, 'day', p_today, 'sign', sign,
    'text', case when x.push_hidden then 'Bo has something for you.' else public.message_for_him(p_owner, p_today) end);
end $$;

-- Whose morning begins within the next half hour? Each of them once a day. The function "good-morning" wakes their phones without a word,
-- and they fetch today's message themselves. It is the same for everybody, whatever she did or didn't say.
create function public.mornings() returns table (kind text, token text, owner uuid)
language sql security definer set search_path = '' as $$
  with due as (
    select x.user_id, (now() at time zone x.zone)::date as today from public.partners x
     where x.push_token is not null and x.zone is not null and x.morning is not null
       and (x.morning - (extract(hour from now() at time zone x.zone) * 60 + extract(minute from now() at time zone x.zone))::int) between 0 and 30
       and x.woken is distinct from (now() at time zone x.zone)::date
     for update skip locked)
  update public.partners x set woken = due.today from due where x.user_id = due.user_id returning x.push_kind, x.push_token, x.user_id
$$;

revoke all on function public.forget_told(), public.his_day(uuid, date), public.partner_device(text, text, text, boolean, text, int), public.mornings() from public, anon, authenticated;
grant execute on function public.partner_device(text, text, text, boolean, text, int) to anon, authenticated;
grant execute on function public.mornings() to service_role;

-- Two changes with the same time: the later one in the list wins. Until now the first could be stamped a moment too late, and the second got lost.
-- `apply_changes` sets the times itself and runs as the owner of the database. Only apps from before it write with her own rights, and need the stamp.
create or replace function public.touch_log() returns trigger language plpgsql set search_path = '' as $$
declare stamp bigint := extract(epoch from clock_timestamp()) * 1000;
begin
  if tg_op = 'UPDATE' then
    new.updated_at := now();
    if new.edited is distinct from old.edited or current_user <> 'authenticated' then return new; end if;
    new.edited := old.edited || (select coalesce(jsonb_object_agg(f.key, stamp), '{}') from jsonb_each(public.log_fields(new)) f where f.value is distinct from public.log_fields(old) -> f.key);
  elsif new.edited = '{}' then
    new.edited := (select coalesce(jsonb_object_agg(f.key, stamp), '{}') from jsonb_each(public.log_fields(new)) f where f.value not in ('null', '[]', 'false'));
  end if;
  return new;
end $$;

insert into supabase_migrations.schema_migrations (version, name) values ('20261226010000', 'consent_and_sharing'), ('20261226020000', 'no_estimates_on_the_server'), ('20261226030000', 'his_daily_experience'), ('20261226040000', 'same_moment');
commit;
select 'Done. Go back to Claude.' as yules;
