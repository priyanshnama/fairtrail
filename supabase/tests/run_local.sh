#!/usr/bin/env bash
# Runs the migrations and ledger tests on a throwaway local PostgreSQL cluster.
# Needs Postgres binaries (e.g. `brew install postgresql@14`). Touches nothing else.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
PORT="${PGPORT_TEST:-54999}"
BIN="$(dirname "$(readlink -f "$(command -v postgres)")")"

cleanup() { "$BIN/pg_ctl" -D "$WORK/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$WORK"; }
trap cleanup EXIT

"$BIN/initdb" -D "$WORK/data" -U postgres --auth=trust >/dev/null
"$BIN/pg_ctl" -D "$WORK/data" -o "-p $PORT -k $WORK -c listen_addresses=''" -l "$WORK/pg.log" -w start >/dev/null

run() { psql -h "$WORK" -p "$PORT" -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

run -f "$HERE/00_stub_supabase.sql"
for f in "$HERE"/../migrations/*.sql; do echo "migration: $(basename "$f")"; run -f "$f"; done
run -f "$HERE/10_ledger_integrity.sql"
run -f "$HERE/20_invites.sql"
run -f "$HERE/30_notifications.sql"
run -f "$HERE/40_recurring.sql"
