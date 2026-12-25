-- The same table as in tests/web/mood_rule.test.mjs.
do $$ begin
  perform pg_temp.ok((select string_agg(public.expected_mood(d, 28, 5), ',' order by d) from generate_series(1, 28) d)
    = 'tired,tired,sensitive,sensitive,sensitive,energetic,energetic,energetic,happy,happy,happy,happy,happy,happy,happy,calm,calm,calm,calm,calm,calm,sensitive,sensitive,sensitive,irritated,irritated,irritated,irritated', 'the mood rule has changed in the database only');
  perform pg_temp.ok(public.expected_mood(43, 28, 5) is null, 'a very late period still has a mood');
end $$;
