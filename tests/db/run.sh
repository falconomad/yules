#!/usr/bin/env bash
# Builds the database from the migrations in a throwaway Postgres and runs every *.test.sql against it.
# Never point this at the live project: it refuses any host that isn't this computer.
#   tests/db/run.sh            starts its own temporary server (needs Postgres 15 or newer)
#   PGHOST=localhost ... run.sh uses a server that is already running, as in the automatic checks
set -euo pipefail
cd "$(dirname "$0")/../.."
export PGOPTIONS='--client-min-messages=warning'
own=''
if [ -z "${PGHOST:-}" ]; then
  bin=$(pg_config --bindir 2>/dev/null || true)
  [ -x "$bin/initdb" ] || bin=$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)
  own=$(mktemp -d)
  as=(); if [ "$(id -u)" = 0 ]; then chown postgres "$own"; as=(runuser -u postgres --); fi
  stop() { "${as[@]}" "$bin/pg_ctl" -D "$own/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$own"; }
  trap stop EXIT
  "${as[@]}" "$bin/initdb" -D "$own/data" -A trust -U postgres >/dev/null
  "${as[@]}" "$bin/pg_ctl" -D "$own/data" -o "-k $own -c listen_addresses=''" -l "$own/log" -w start >/dev/null
  export PGHOST=$own PGUSER=postgres
fi
case "$PGHOST" in localhost|127.0.0.1|/*) ;; *) echo "Only a local test database, not $PGHOST" >&2; exit 2;; esac

db="yules_test_$$"
psql -qX -d postgres -c "create database $db"
run() { psql -qXAt -v ON_ERROR_STOP=1 -d "$db" "$@"; }
run -f tests/db/supabase.sql
for f in supabase/migrations/*.sql; do run -f "$f" >/dev/null; done

failed=0
for f in tests/db/*.test.sql; do
  # Every test runs alone and leaves nothing behind.
  if out=$({ echo 'begin;'; cat tests/db/helpers.sql "$f"; echo 'rollback;'; } | run 2>&1); then echo "ok    $(basename "$f" .test.sql)"
  else failed=1; echo "FAIL  $(basename "$f" .test.sql)"; echo "$out" | grep -E 'ERROR' | head -3 | sed 's/^/      /'; fi
done
# Two phones, a bad connection, and the real function. Needs Node.
if command -v node >/dev/null; then node tests/db/bad_connection.mjs "$db" || failed=1
else failed=1; echo "FAIL  bad_connection: Node is missing"; fi
psql -qX -d postgres -c "drop database $db"
exit $failed
