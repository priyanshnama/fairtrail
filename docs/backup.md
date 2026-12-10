# Backups (free tier)

Supabase's free plan has no automatic backups, and a project idle for a week
is paused. Until Fairtrail pays for Supabase Pro, run `scripts/backup.sh`
weekly. It copies the database dump and the receipt photos to a Cloudflare R2
bucket (free up to about 10 GB). The events table is append-only and
hash-chained, so a restored dump can be checked with `verifyChain`.

## One-off setup

1. Cloudflare dashboard > R2 > create bucket `fairtrail-backups`, then create an
   API token (Object Read & Write) for that bucket.
2. Supabase dashboard > Project settings > Storage > S3 connection: create an
   access key. Also copy the database connection string (use the direct or
   session-pooler URL, not the transaction pooler, for `pg_dump`).
3. Install `pg_dump` (same major version as the Supabase database) and `rclone`
   (`brew install libpq rclone`).
4. Export the variables listed at the top of `scripts/backup.sh` in the shell
   or scheduler that runs it. Never commit them.

## Scheduled on GitHub

`.github/workflows/backup.yml` runs the script every Sunday (and on demand from
the Actions tab). Add these repository secrets: `SUPABASE_DB_URL`,
`SUPABASE_S3_ENDPOINT`, `SUPABASE_S3_KEY_ID`, `SUPABASE_S3_SECRET`,
`R2_ENDPOINT`, `R2_KEY_ID`, `R2_SECRET`. GitHub runners have no IPv6, so
`SUPABASE_DB_URL` must be the **session pooler** connection string (IPv4), not
the direct one.

## Run by hand


```bash
scripts/backup.sh
```

Schedule it weekly (macOS `launchd`/`cron`, or a scheduled CI job with the
values stored as secrets). The script keeps the last 12 dumps and never deletes
receipts from the backup.

## Restore

```bash
gunzip -c db-<stamp>.sql.gz | psql "$NEW_DB_URL"
rclone copy R2:fairtrail-backups/receipts SB:receipts
```

Restoring into a fresh project means re-applying `supabase/migrations/*`
first, then loading the dump data.

## Move to Pro

When the first families are paying, upgrade to Supabase Pro (daily backups,
no pausing) and keep this script as a second, independent copy.
