-- Signed record certificates.
--
-- A certificate says: "at this moment Fairtrail held a ledger whose chain ended
-- at <head_hash> after <head_seq> events". It is signed by the issue-record Edge
-- Function. Rows are append-only, like the events table, and are never deleted,
-- so a certificate keeps verifying after the family's Pro plan ends.
--
-- Written and read only by service-role Edge Functions: no client policy at all.

create table public.record_certificates (
  id uuid primary key,
  family_id uuid not null references public.families (id),
  head_seq bigint not null check (head_seq > 0),
  head_hash text not null check (head_hash ~ '^[0-9a-f]{64}$'),
  period_start_micros bigint not null,
  period_end_micros bigint not null,
  issued_at_micros bigint not null,
  key_id text not null,
  signature text not null,
  issued_by uuid not null references auth.users (id),
  unique (family_id, head_seq, issued_at_micros)
);
create index record_certificates_family_idx on public.record_certificates (family_id);

alter table public.record_certificates enable row level security;
revoke all on public.record_certificates from anon, authenticated;

create function public.record_certificates_block_mutation() returns trigger
language plpgsql as $$
begin
  raise exception 'record_certificates is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

create trigger record_certificates_no_update_delete
  before update or delete on public.record_certificates
  for each row execute function public.record_certificates_block_mutation();

create trigger record_certificates_no_truncate
  before truncate on public.record_certificates
  for each statement execute function public.record_certificates_block_mutation();

-- Current head of a family's ledger, with the covered period as epoch microseconds
-- (same unit the hash recipe uses). Service role only.
create function public.record_head(fid uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'seq', h.seq,
    'hash', h.hash,
    'period_start_micros',
      (select (extract(epoch from f.created_at) * 1000000)::bigint
         from public.events f where f.family_id = fid and f.seq = 1),
    'period_end_micros', (extract(epoch from h.created_at) * 1000000)::bigint
  )
  from public.events h
  where h.family_id = fid
  order by h.seq desc
  limit 1
$$;

revoke all on function public.record_head(uuid) from public, anon, authenticated;
