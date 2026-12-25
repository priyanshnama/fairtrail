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
run -f "$HERE/70_account_deletion.sql"

# Concurrency: both parents delete their accounts at the same moment. The one
# that commits second must notice the family is now empty. It may not strand
# the family, and may not erase it before its receipt files were removed: it
# fails, and the retry (list, remove files, erase) finishes the job.
C1=c1000000-0000-4000-8000-000000000001
C2=c2000000-0000-4000-8000-000000000002
RFID="$(run -At -c "select family_id from public.family_members where user_id = '$C1'")"
( run -At -c "begin; set role service_role; select public.erase_account_data('$C1', '{}'); select pg_sleep(2); commit;" >/dev/null 2>"$WORK/c.err"; echo $? >"$WORK/c.code" ) &
sleep 0.7
set +e
run -At -c "set role service_role; select public.erase_account_data('$C2', '{}');" >/dev/null 2>"$WORK/d.err"; D_CODE=$?
set -e
wait
STILL="$(run -At -c "select count(*) from public.family_members where family_id = '$RFID' and user_id = '$C2'")"
LISTED="$(run -At -c "set role service_role; select public.prepare_account_deletion('$C2') = array['$RFID']::uuid[]" | tail -n 1)"
run -At -c "set role service_role; select public.erase_account_data('$C2', array['$RFID']::uuid[]);" >/dev/null
LEFT="$(run -At -c "select (select count(*) from public.families where id = '$RFID') + (select count(*) from public.events where family_id = '$RFID') + (select count(*) from public.family_members where family_id = '$RFID')")"
if [ -n "$RFID" ] && [ "$(cat "$WORK/c.code")" = 0 ] && [ "$D_CODE" != 0 ] && grep -q family_not_prepared "$WORK/d.err" \
   && [ "$STILL" = 1 ] && [ "$LISTED" = t ] && [ "$LEFT" = 0 ]; then
  echo "ACCOUNT DELETION CONCURRENCY TEST PASSED"
else
  echo "ACCOUNT DELETION CONCURRENCY TEST FAILED (rfid=$RFID a=$(cat "$WORK/c.code") b=$D_CODE still=$STILL listed=$LISTED left=$LEFT)"; cat "$WORK/c.err" "$WORK/d.err"; exit 1
fi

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
