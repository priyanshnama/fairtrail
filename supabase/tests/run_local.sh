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
run -f "$HERE/50_plans.sql"
run -f "$HERE/60_certificates.sql"

# Concurrency: two saves racing for the 5th receipt must not both succeed.
U1=11111111-1111-1111-1111-111111111111
FID="$(run -At -f "$HERE/51_plan_concurrency_setup.sql")"
SAVE="begin; set role authenticated; select set_config('request.jwt.claim.sub', '$U1', false); select public.t_log('$FID', '$U1', true);"
( run -At -c "$SAVE select pg_sleep(2); commit;" >/dev/null 2>"$WORK/a.err"; echo $? >"$WORK/a.code" ) &
sleep 0.7
set +e
run -At -c "$SAVE commit;" >/dev/null 2>"$WORK/b.err"; B_CODE=$?
set -e
wait
USED="$(run -At -c "select public.plan_status('$FID', now()) ->> 'receipts_used'")"
if [ "$(cat "$WORK/a.code")" = 0 ] && [ "$B_CODE" != 0 ] && grep -q plan_limit_receipts "$WORK/b.err" && [ "$USED" = 5 ]; then
  echo "PLAN CONCURRENCY TEST PASSED"
else
  echo "PLAN CONCURRENCY TEST FAILED (a=$(cat "$WORK/a.code") b=$B_CODE used=$USED)"; cat "$WORK/b.err"; exit 1
fi
