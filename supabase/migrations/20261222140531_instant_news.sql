-- Where his phone can be reached at once. It belongs to the connection: remove him, and it is gone.
alter table public.partners
  add column push_kind text check (push_kind in ('apns','apns-dev','fcm')),
  add column push_token text check (char_length(push_token) between 20 and 4096),
  add column push_hidden boolean not null default false,
  add column told_sign text,
  add column told_at timestamptz;

create function public.partner_device(p_token text, p_kind text, p_push text, p_hidden boolean) returns void
language sql security definer set search_path = '' as $$
  update public.partners set push_kind = p_kind, push_token = p_push, push_hidden = coalesce(p_hidden, false)
   where token_hash = sha256(convert_to(p_token, 'UTF8'));
$$;

-- For the function "tell-partner" only. Returns what to send, and never the same news twice or more than once in 20 seconds.
create function public.news_for(p_owner uuid, p_today date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  x public.partners; l public.day_logs; sign text; line public.messages; her text;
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
  line := public.message_for(p_owner, p_today);
  select name into her from public.profiles where user_id = p_owner;
  return jsonb_build_object('state', 'send', 'kind', x.push_kind, 'token', x.push_token, 'day', p_today, 'sign', sign,
    'text', case when x.push_hidden then 'Bo has something for you.' else line.him end);
end $$;
create function public.news_told(p_owner uuid, p_sign text) returns void language sql security definer set search_path = '' as $$
  update public.partners set told_sign = p_sign, told_at = now() where user_id = p_owner;
$$;
create function public.news_unreachable(p_owner uuid, p_push text) returns void language sql security definer set search_path = '' as $$
  update public.partners set push_token = null, push_kind = null where user_id = p_owner and push_token = p_push;
$$;

revoke all on function public.partner_device(text, text, text, boolean), public.news_for(uuid, date), public.news_told(uuid, text), public.news_unreachable(uuid, text) from public, anon, authenticated;
grant execute on function public.partner_device(text, text, text, boolean) to anon, authenticated;
grant execute on function public.news_for(uuid, date), public.news_told(uuid, text), public.news_unreachable(uuid, text) to service_role;
