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
