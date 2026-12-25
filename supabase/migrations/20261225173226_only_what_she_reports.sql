-- His phone only ever learns what she reports. Everything worked out from her cycle stays on her side,
-- because an estimate, a message chosen by an estimate, or a message for tomorrow gives the cycle away.

-- For the days she says nothing. Good on any day, so they say nothing about this one.
insert into public.messages (mood, cheeky, her, him) values
  ('quiet', false, 'An ordinary day is allowed to be just that.', 'Make her favourite drink before she thinks of it. If she’s had one, more for you.'),
  ('quiet', false, 'You don’t have to report anything today.', 'Send her a photo of something that made you smile. No reply needed.'),
  ('quiet', false, 'Nothing to add? That’s fine too.', 'Do one small job at home today and don’t announce it.'),
  ('quiet', false, 'Pip is around if you feel like talking.', 'Ask her about the best part of her day. Then ask one more question.'),
  ('quiet', false, 'Today can stay between you and you.', 'Suggest a short walk together. If it’s a no, the offer still counts.'),
  ('quiet', false, 'No entry, no problem.', 'Tell her one thing you like about living life with her. One sentence will do.'),
  ('quiet', false, 'A blank page is a kind of answer.', 'Put your phone away for dinner tonight. Yours, not hers.'),
  ('quiet', false, 'Take the day as it comes.', 'Play a song you both love while you tidy up. Dancing is optional.'),
  ('quiet', false, 'Pip kept your seat warm.', 'Thank her for something she did this week that nobody mentioned.'),
  ('quiet', false, 'Come back whenever you like.', 'Offer to plan something small for the weekend, and let her have the last word.');

-- His side of a day's message. It must never use her periods, her cycle settings, mood_on or expected_mood,
-- and a pregnancy counts only once she shares it. Internal: it is not callable from outside.
create function public.message_for_him(p_owner uuid, p_day date) returns text
language plpgsql stable set search_path = '' as $$
declare
  prof public.profiles; l public.day_logs; is_flirty boolean; shared boolean; wanted text; allow boolean; n int; line text;
begin
  select * into prof from public.profiles where user_id = p_owner;
  select * into l from public.day_logs where user_id = p_owner and day = p_day;
  is_flirty := coalesce('flirty' = any(l.symptoms), false);
  shared := prof.due_date is not null and prof.share_pregnancy;
  wanted := case when is_flirty then 'flirty' when l.mood is not null then l.mood when shared then 'expecting' else 'quiet' end;
  allow := is_flirty or (prof.cheeky and not shared);
  select count(*) into n from public.messages m where m.mood = wanted and (allow or not m.cheeky);
  if n = 0 then return null; end if;
  select m.him into line from public.messages m where m.mood = wanted and (allow or not m.cheeky)
   order by m.id offset ((p_day - date '2000-01-01') % n) limit 1;
  return replace(line, '{her}', prof.name);
end $$;

-- The same name, inputs and fields as before, so installed apps keep working.
create or replace function public.partner_view(p_token text, p_today date default current_date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  owner_id uuid;
  result jsonb;
begin
  if p_token is null or char_length(p_token) <> 64 then return null; end if;
  update public.partners set last_seen = now()
   where token_hash = sha256(convert_to(p_token, 'UTF8')) returning user_id into owner_id;
  if owner_id is null then return null; end if;
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  -- Only what she reported for today leaves this function, and a pregnancy only if she shares it.
  -- The apps plan a week of mornings from `week`, so the days ahead are there, but they all say the same.
  select jsonb_build_object('name', p.name,
      'mood', l.mood,
      'from_her', l.mood is not null,
      'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb),
      'expecting', p.due_date is not null and p.share_pregnancy,
      'week', (select jsonb_agg(jsonb_build_object('day', p_today + n, 'text',
                 case when n = 0 then public.message_for_him(owner_id, p_today) else 'Bo has a small idea for today. Open Yules to see it.' end) order by n) from generate_series(0, 6) n))
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

-- The instant message uses the same words as his screen.
create or replace function public.news_for(p_owner uuid, p_today date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  x public.partners; l public.day_logs; sign text;
begin
  p_today := least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1);
  select * into x from public.partners where user_id = p_owner for update;
  if x.user_id is null then return jsonb_build_object('state', 'nobody'); end if;
  if x.push_token is null then return jsonb_build_object('state', 'unreachable'); end if;
  select * into l from public.day_logs where user_id = p_owner and day = p_today;
  if l.mood is null then return jsonb_build_object('state', 'nothing'); end if;
  sign := p_today || l.mood || array_to_string(l.symptoms, ',');
  if sign = x.told_sign then return jsonb_build_object('state', 'known'); end if;
  if x.told_at > now() - interval '20 seconds' then return jsonb_build_object('state', 'busy'); end if;
  return jsonb_build_object('state', 'send', 'kind', x.push_kind, 'token', x.push_token, 'day', p_today, 'sign', sign,
    'text', case when x.push_hidden then 'Bo has something for you.' else public.message_for_him(p_owner, p_today) end);
end $$;

-- Instant messages keep the words back until he asks for them.
alter table public.partners alter column push_hidden set default true;
update public.partners set push_hidden = true;
create or replace function public.partner_device(p_token text, p_kind text, p_push text, p_hidden boolean) returns void
language sql security definer set search_path = '' as $$
  update public.partners set push_kind = p_kind, push_token = p_push, push_hidden = coalesce(p_hidden, true)
   where token_hash = sha256(convert_to(p_token, 'UTF8'));
$$;

revoke all on function public.message_for_him(uuid, date) from public, anon, authenticated;
