-- If she says nothing, his phone gets one and the same answer: on every day of every cycle, late, very late,
-- during a pregnancy she has not shared, and when she keeps back what she did write down.
create function pg_temp.all_he_gets() returns jsonb language sql as $$ select jsonb_agg(pg_temp.his(current_date + n) order by n) from generate_series(-1, 1) n $$;
do $$ declare first jsonb; now_ jsonb; l int; p int; d int; id uuid; begin
  foreach l in array array[21, 28, 35, 60] loop
    foreach p in array array[3, 5, 7] loop
      for d in 0 .. l + 20 loop
        id := pg_temp.couple(d, l, p);
        now_ := pg_temp.all_he_gets();
        first := coalesce(first, now_);
        perform pg_temp.ok(now_ = first, format('cycle %s, period %s, day %s: he can tell', l, p, d + 1));
      end loop;
    end loop;
  end loop;
  perform pg_temp.ok(jsonb_array_length(first -> 1 -> 'ideas') = 3 and pg_temp.about(first -> 1 -> 'week' -> 0 ->> 'text') = 'quiet', 'a quiet day has nothing for him: ' || first::text);
  id := pg_temp.couple(19);
  update public.profiles set due_date = current_date + 200 where user_id = id;
  perform pg_temp.ok(pg_temp.all_he_gets() = first, 'he can tell that there is a pregnancy she has not shared');
  id := pg_temp.couple(19);
  update public.profiles set cheeky = false where user_id = id;
  perform pg_temp.ok(pg_temp.all_he_gets() = first, 'he can tell which messages she chose');
  id := pg_temp.couple(19);
  insert into public.day_logs (user_id, day, mood, symptoms, note) select id, current_date + n, 'irritated', '{flirty,cramps}', 'x' from generate_series(-1, 1) n;
  update public.profiles set shares = '{}' where user_id = id;
  perform pg_temp.ok(pg_temp.all_he_gets() = first, 'he can tell that she keeps something back');
  id := pg_temp.couple(19);
  insert into public.day_logs (user_id, day, mood) select id, current_date + n, 'tired' from generate_series(-1, 1) n;
  update public.profiles set paused = true where user_id = id;
  perform pg_temp.ok(pg_temp.all_he_gets() = first, 'he can tell that she has paused');
end $$;

-- The same for weeks in a row, idea by idea: silence, a pause and something she keeps back can't be told apart. And the everyday ideas don't wear out.
create function pg_temp.weeks(p uuid) returns jsonb language sql as $$ select jsonb_agg(jsonb_build_array(t.open, t.close, t.ideas) order by d) from generate_series(1, 40) d, lateral public.his_day(p, current_date + d) t $$;
do $$ declare who uuid := pg_temp.couple(19); first jsonb := pg_temp.weeks(who); how text; again int; begin
  perform pg_temp.ok((select count(*) from public.lines where part = 'idea' and situation = 'quiet') >= 8, 'too few ideas for a quiet day');
  select min(b.day - a.day) into again from public.told a join public.told b on b.user_id = a.user_id and b.day > a.day
    join public.lines i on i.situation = 'quiet' and i.id = any(a.ideas) and i.id = any(b.ideas) where a.user_id = who;
  perform pg_temp.ok(again >= 8, 'an everyday idea comes back after ' || again || ' days');
  foreach how in array array['paused','kept back','taken back'] loop
    who := pg_temp.couple(3, 35, 7);
    insert into public.day_logs (user_id, day, mood, symptoms) select who, current_date + d, 'tired', '{cramps}' from generate_series(1, 40) d;
    if how = 'paused' then update public.profiles set paused = true where user_id = who;
    elsif how = 'kept back' then update public.profiles set shares = '{}' where user_id = who;
    else insert into public.consents (user_id, what, version, given) values (who, 'sharing', '1', false); end if;
    perform pg_temp.ok(pg_temp.weeks(who) = first, how || ': over some weeks he can tell');
  end loop;
end $$;
-- No line for such a day hints that she has said nothing, or why.
do $$ declare w text; begin
  select string_agg(words, ' / ') into w from public.lines where situation = 'quiet' and words ~* '\m(silent|silence|quiet|said nothing|says nothing|hasn’t|no news|no word|nothing new|cycle|period|pms|hormon\w*)\M';
  perform pg_temp.ok(w is null, 'a hint: ' || w);
end $$;
