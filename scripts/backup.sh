#!/usr/bin/env bash
# Backs up the Fairtrail Supabase project to a Cloudflare R2 bucket:
#   1. database dump (all tables, including the append-only events ledger)
#   2. receipt photos (Supabase Storage bucket "receipts")
# Run it weekly (cron, launchd or a scheduled CI job). See docs/backup.md.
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
KEEP_DUMPS="${KEEP_DUMPS:-12}"   # how many weekly dumps to keep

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

echo "Dumping database..."
pg_dump "$SUPABASE_DB_URL" --no-owner --no-privileges --schema=public \
  | gzip > "$work/db-$stamp.sql.gz"
test -s "$work/db-$stamp.sql.gz"

echo "Uploading dump..."
rclone copyto "$work/db-$stamp.sql.gz" "R2:$R2_BUCKET/db/db-$stamp.sql.gz"

# Receipts are never changed or deleted by the app, so a plain copy (which
# never deletes on the destination) is the right mode.
echo "Copying receipts..."
rclone copy "SB:receipts" "R2:$R2_BUCKET/receipts" --transfers 4

echo "Pruning old dumps (keeping $KEEP_DUMPS)..."
rclone lsf "R2:$R2_BUCKET/db" | sort | head -n "-$KEEP_DUMPS" \
  | while read -r f; do [ -n "$f" ] && rclone deletefile "R2:$R2_BUCKET/db/$f"; done || true

echo "Backup done: $stamp"
