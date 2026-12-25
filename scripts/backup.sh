#!/usr/bin/env bash
# Backs up the Fairtrail Supabase project to a Cloudflare R2 bucket:
#   1. database dump (all tables, including the append-only events ledger)
#   2. receipt photos (Supabase Storage bucket "receipts"); photos removed at
#      the source are kept 30 days in receipts-removed/ and then dropped
# Run it daily (cron, launchd or a scheduled CI job). See docs/backup.md.
#
# Needs: pg_dump (same major version as the Supabase database), rclone, gzip.
# Reads secrets ONLY from the environment. Never commit them.
set -euo pipefail

: "${SUPABASE_DB_URL:?postgres connection string (Project settings > Database)}"
: "${SUPABASE_S3_ENDPOINT:?https://<ref>.supabase.co/storage/v1/s3}"
: "${SUPABASE_S3_KEY_ID:?Storage > S3 access key id}"
: "${SUPABASE_S3_SECRET:?Storage > S3 secret}"
: "${R2_ENDPOINT:?https://<account>.r2.cloudflarestorage.com}"
: "${R2_KEY_ID:?}"
: "${R2_SECRET:?}"
R2_BUCKET="${R2_BUCKET:-fairtrail-backups}"
KEEP_DUMPS="${KEEP_DUMPS:-30}"   # how many daily dumps to keep
KEEP_REMOVED_DAYS="${KEEP_REMOVED_DAYS:-30}"   # how long removed receipts stay

stamp="$(date -u +%Y%m%dT%H%M%SZ)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# rclone remotes defined through env so no config file or secrets on disk.
export RCLONE_CONFIG_SB_TYPE=s3 RCLONE_CONFIG_SB_PROVIDER=Other
export RCLONE_CONFIG_SB_ENDPOINT="$SUPABASE_S3_ENDPOINT"
export RCLONE_CONFIG_SB_ACCESS_KEY_ID="$SUPABASE_S3_KEY_ID"
export RCLONE_CONFIG_SB_SECRET_ACCESS_KEY="$SUPABASE_S3_SECRET"
export RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ENDPOINT="$R2_ENDPOINT"
export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$R2_KEY_ID"
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$R2_SECRET"
# An R2 "Object Read & Write" token may not list or create buckets. Without this
# rclone checks the bucket before every upload and fails with AccessDenied.
export RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true

# A free Supabase project that was idle can take a moment to accept
# connections, so try the dump a few times before giving up.
echo "Dumping database..."
dumped=0
for attempt in 1 2 3; do
  if pg_dump "$SUPABASE_DB_URL" --no-owner --no-privileges --schema=public \
       | gzip > "$work/db-$stamp.sql.gz"; then
    dumped=1
    break
  fi
  echo "pg_dump failed (attempt $attempt of 3)."
  [ "$attempt" -lt 3 ] && sleep 30
done
if [ "$dumped" -ne 1 ]; then
  echo "Could not dump the database. If the error says the database is not" >&2
  echo "available, the Supabase project is probably paused: restore it in the" >&2
  echo "Supabase dashboard, then run this workflow again." >&2
  exit 1
fi
test -s "$work/db-$stamp.sql.gz"

echo "Uploading dump..."
rclone copyto "$work/db-$stamp.sql.gz" "R2:$R2_BUCKET/db/db-$stamp.sql.gz"

# Receipts are never changed, and are removed only when a family is erased
# (account deletion). Mirror the bucket, but do not drop a removed file at once:
# move it to a dated folder and keep it KEEP_REMOVED_DAYS days. That protects
# against an accidental wipe of the source, and still lets us say truthfully
# that erased data leaves the backups after that many days.
echo "Copying receipts..."
rclone sync "SB:receipts" "R2:$R2_BUCKET/receipts" --transfers 4 \
  --backup-dir "R2:$R2_BUCKET/receipts-removed/$stamp"

echo "Dropping receipts removed more than $KEEP_REMOVED_DAYS days ago..."
cutoff="$(date -u -d "$KEEP_REMOVED_DAYS days ago" +%Y%m%d 2>/dev/null \
  || date -u -v-"${KEEP_REMOVED_DAYS}"d +%Y%m%d)"
rclone lsf --dirs-only "R2:$R2_BUCKET/receipts-removed" 2>/dev/null \
  | while read -r d; do
      day="${d%%T*}"   # folder names start with the run's date, YYYYMMDD
      case "$day" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9])
          if [ "$day" -lt "$cutoff" ]; then
            rclone purge "R2:$R2_BUCKET/receipts-removed/${d%/}"
          fi ;;
      esac
    done || true

echo "Pruning old dumps (keeping $KEEP_DUMPS)..."
rclone lsf "R2:$R2_BUCKET/db" | sort | head -n "-$KEEP_DUMPS" \
  | while read -r f; do [ -n "$f" ] && rclone deletefile "R2:$R2_BUCKET/db/$f"; done || true

echo "Backup done: $stamp"
