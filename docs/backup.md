# Backups (free tier)

Supabase's free plan has no automatic backups, and a project idle for a week
is paused. Until Fairtrail pays for Supabase Pro, run `scripts/backup.sh`
daily. It copies the database dump and the receipt photos to a Cloudflare R2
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

`.github/workflows/backup.yml` runs the script every day (and on demand from
the Actions tab). Add these repository secrets: `SUPABASE_DB_URL`,
`SUPABASE_S3_ENDPOINT`, `SUPABASE_S3_KEY_ID`, `SUPABASE_S3_SECRET`,
`R2_ENDPOINT`, `R2_KEY_ID`, `R2_SECRET`. GitHub runners have no IPv6, so
`SUPABASE_DB_URL` must be the **session pooler** connection string (IPv4), not
the direct one.

## Run by hand


```bash
scripts/backup.sh
```

Schedule it daily (macOS `launchd`/`cron`, or a scheduled CI job with the
values stored as secrets). The script keeps the last 30 dumps. Receipt photos
are mirrored: a photo removed at the source (only account deletion does that)
is moved to `receipts-removed/<run date>/` and dropped 30 days later. So erased
data is gone from the backups within 30 days, which is the figure the privacy
policy and the account deletion page should state.

## When a run fails

The first four runs (December 2026) failed for three different reasons. They
are the ones to check first:

| Message | Cause | Fix |
| --- | --- | --- |
| `tls: handshake failure` on upload | `R2_ENDPOINT` is wrong | It must be exactly `https://<account id>.r2.cloudflarestorage.com`, with no bucket name and no path. |
| `AccessDenied` on upload | The R2 token cannot check or create buckets | Handled in the script (`RCLONE_CONFIG_R2_NO_CHECK_BUCKET`). If it still appears, the token lacks Object Read & Write on `fairtrail-backups`: create a new token for that bucket and update `R2_KEY_ID` and `R2_SECRET`. |
| `connection to database not available` from `pg_dump` | The Supabase project is paused (free plan, about a week idle) | Restore the project in the Supabase dashboard and run the workflow again. The daily schedule keeps it awake afterwards. |

GitHub emails the repository owner when a scheduled run fails; do not ignore
that mail, because on the free plan this backup is the only copy.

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
