-- One theme a day, told in two ways. The texts live here, so new ones need no app update.
create table public.messages (
  id int generated always as identity primary key,
  mood text not null,
  cheeky boolean not null,
  her text not null,
  him text not null
);
alter table public.messages enable row level security;
revoke all on public.messages from anon, authenticated;

-- Her switch, for both phones.
alter table public.profiles add column cheeky boolean not null default true;

-- 'flirty' only ever comes from her own tap, never from the calendar.
alter table public.day_logs drop constraint day_logs_symptoms_check;
alter table public.day_logs add constraint day_logs_symptoms_check check (symptoms <@ array['cramps','bloating','headache','acne','backache','flirty']);

-- Both sides of today's message. Internal: it is not callable from outside.
create function public.message_for(p_owner uuid, p_today date) returns public.messages
language plpgsql stable set search_path = '' as $$
declare
  wanted text; allow boolean; n int; pick public.messages;
begin
  select case when 'flirty' = any(l.symptoms) then 'flirty' else coalesce(l.mood, public.expected_mood(
           p_today - (select max(s.start_date) from public.periods s where s.user_id = p_owner and s.start_date <= p_today) + 1, p.cycle_length, p.period_length)) end,
         p.cheeky or coalesce('flirty' = any(l.symptoms), false)
    into wanted, allow
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today where p.user_id = p_owner;
  select count(*) into n from public.messages m where m.mood = wanted and (allow or not m.cheeky);
  if n = 0 then return null; end if;
  select m.* into pick from public.messages m where m.mood = wanted and (allow or not m.cheeky)
   order by m.id offset ((p_today - date '2000-01-01') % n) limit 1;
  pick.her := replace(pick.her, '{him}', coalesce((select x.name from public.partners x where x.user_id = p_owner), 'your person'));
  pick.him := replace(pick.him, '{her}', (select x.name from public.profiles x where x.user_id = p_owner));
  return pick;
end $$;

create function public.my_message(p_today date default current_date) returns text
language sql stable security definer set search_path = '' as $$
  select (public.message_for(auth.uid(), least(greatest(coalesce(p_today, current_date), current_date - 1), current_date + 1))).her
$$;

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
  -- Only finished texts and the mood leave this function. No date, no day number, no phase.
  select jsonb_build_object('name', p.name,
      'mood', coalesce(l.mood, public.expected_mood(p_today - (select max(s.start_date) from public.periods s where s.user_id = owner_id and s.start_date <= p_today) + 1, p.cycle_length, p.period_length)),
      'from_her', l.mood is not null,
      'symptoms', coalesce(to_jsonb(l.symptoms), '[]'::jsonb),
      'message', (public.message_for(owner_id, p_today)).him)
    into result
    from public.profiles p left join public.day_logs l on l.user_id = p.user_id and l.day = p_today
   where p.user_id = owner_id;
  return result;
end $$;

revoke all on function public.message_for(uuid, date), public.my_message(date) from public, anon, authenticated;
grant execute on function public.my_message(date) to authenticated;

insert into public.messages (mood, cheeky, her, him) values
  ('happy', true, 'Warning: you’re dangerously charming today. Use it wisely. Or don’t.', 'She’s in a really good mood. Wear the nice shirt. You know the one.'),
  ('happy', false, 'Main character energy. The rest of us are extras.', 'She’s glowing today. Say it out loud, don’t just think it.'),
  ('happy', true, 'Good hair, good mood, good luck to {him}.', 'Condom check! Is the drawer full or full of hope? Good habit any day of the month.'),
  ('happy', false, 'Today is a yes day. Pick something fun and drag {him} along.', 'If she suggests a plan tonight, the answer is “I’ll get my coat”.'),
  ('happy', true, 'You could flirt with a lamp today and it would light up.', 'Flirt like it’s your first date. This time you already know her coffee order.'),
  ('happy', false, 'Compliments are coming. Practise saying “I know”.', 'One real compliment before noon. “You look nice” is a warm-up, not a compliment.'),
  ('happy', true, 'Playlist on, lights low? Just an idea. A very good one.', 'Clean sheets, good music, zero expectations. That’s the whole trick.'),
  ('energetic', false, 'You’ve got energy for two. {him} is about to find out.', 'She’s fully charged. Stretch first.'),
  ('energetic', true, 'All this energy has to go somewhere. We’re not naming places.', 'She has energy to burn. Offer a walk, a dance or your best grin.'),
  ('energetic', false, 'You will reorganise something today. We just don’t know what yet.', 'If the furniture moves, lift with your knees and say it looks better.'),
  ('energetic', true, 'Kitchen dance floor opens at eight. Dress code: optional.', 'Dance with her in the kitchen. Bad moves score higher.'),
  ('energetic', false, 'Start the thing. Today you might even finish it.', 'Her ideas come in bulk today. Say “tell me more”, then mean it.'),
  ('energetic', true, 'Confidence level: texting first and texting bold.', 'Send her a flirty text. Full sentences. No thumbs up.'),
  ('energetic', false, 'Fresh start, fresh socks, slightly unreasonable plans.', 'Today is for big plans. Save “but what about parking” for later.'),
  ('calm', false, 'Soft clothes, slow evening, no apologies.', 'Tonight’s dress code is blanket. Please arrive on time.'),
  ('calm', true, 'Cuddles today. Terms and conditions decided by you.', 'Cuddle first, no hidden agenda. She can smell an agenda.'),
  ('calm', false, 'You’ve earned a boring evening. The luxurious kind.', 'Cook something warm. Toast counts if you add effort.'),
  ('calm', true, 'A back rub would suit you. Leave this open where {him} can see it.', 'Back rub time. A real one, not the kind that ends after nine seconds.'),
  ('calm', false, 'Say no to one thing today. Feel amazing.', 'Quiet company is the plan. Phone face down, please.'),
  ('calm', true, 'Slow kisses rate very highly on days like this.', 'Kiss her like the kettle isn’t boiling.'),
  ('calm', false, 'Snacks are self-care. We checked.', 'Buy her favourite snack. Then the hard part: don’t eat it.'),
  ('sensitive', false, 'If an advert makes you cry today, it was a very good advert.', 'She might cry at an advert. Bring tissues, not jokes.'),
  ('sensitive', false, 'You’re not too much. The world has its volume up.', 'Listen like there’s a test later. There is.'),
  ('sensitive', true, 'Today’s rating: big spoon wanted, small talk not.', 'Big spoon duty tonight. Hands behave, arms work overtime.'),
  ('sensitive', false, 'Be as kind to you as you are to other people’s dogs.', 'Ask: “Do you want ideas or a hug?” It’s a hug.'),
  ('sensitive', false, 'Permission to cancel something. Granted.', 'Say one thing you love about her. “Your lasagne” is a start, but dig deeper.'),
  ('sensitive', true, 'Romance today means someone else doing the dishes.', 'Foreplay today is spelled D-I-S-H-E-S. No refunds if it stays at dishes.'),
  ('sensitive', false, 'Text the friend who gets it.', '“You’re overthinking it” is cancelled today. Try “that sounds hard”.'),
  ('irritated', false, 'Everyone is chewing too loudly. You’re right. They are.', 'Chew quietly. Breathe quietly. Exist, but quietly.'),
  ('irritated', false, 'You’re not grumpy. Everybody else is just wrong.', 'Today’s magic words: “You’re right.” Use freely.'),
  ('irritated', true, 'Today’s safe word is “chocolate”.', 'Sexiest thing you can do today: empty the dishwasher and never mention it.'),
  ('irritated', false, 'Send the angry text to your notes app. Then have a biscuit.', 'Do not say “calm down”. In the history of calm, it has never worked.'),
  ('irritated', true, 'You look hot when you’re furious. {him} knows not to say so.', 'She’s hot when she’s angry. This is information, not something to say.'),
  ('irritated', false, 'Short fuse, excellent aim. Mind the innocent.', 'Approach slowly. Offer snacks. Keep your hands where she can see them.'),
  ('irritated', true, 'Bed today is for diagonal sleeping. Alone, if necessary.', 'Your side of the bed is now 20 centimetres. Be grateful.'),
  ('tired', false, 'Lie down. If anyone asks, you’re charging.', 'She’s on low battery. You’re the charger. Tea counts as electricity.'),
  ('tired', false, 'Horizontal is a perfectly good position. For sleeping.', 'Hot water bottle, blanket, remote. Deliver and retreat.'),
  ('tired', true, 'The only thing getting undone tonight is your top button.', 'Netflix and actual chill. Emphasis on actual.'),
  ('tired', false, 'Today’s to-do list: no.', 'Take one job off her list. Don’t ask which one. You know which one.'),
  ('tired', false, 'Stretchy trousers are a lifestyle, and today you lead it.', 'Dinner is on you. Ordering counts. Asking what she wants nine times doesn’t.'),
  ('tired', true, 'In bed by nine. Not like that. Fine, maybe with socks.', 'In bed by nine, to sleep. Warm her feet and become a legend.'),
  ('tired', false, 'Your body is doing a lot. You may do very little.', 'Chocolate. No speech, no occasion, just chocolate.'),
  ('flirty', true, 'Message delivered. Act natural.', '{her} is feeling flirty. She said so herself. Put the phone down.'),
  ('flirty', true, '{him} knows. Enjoy watching the attempt to be cool.', '{her} sent you a wink. Brush your teeth and be charming.'),
  ('flirty', true, 'Wink sent. You can change your mind any time.', 'Flirty signal from {her}. Check the drawer, then check with her.'),
  ('flirty', true, 'Done. If {him} is home in ten minutes, that’s why.', '{her} says she’s feeling flirty. Your evening plans just changed.'),
  ('flirty', true, 'Signal sent. May the drawer be stocked.', 'Good news from {her}. Condoms first, compliments second, phone never.');
