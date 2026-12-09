-- The append-only ledger.
--
-- Rules enforced here, in the database:
--   * rows can only be inserted, never updated or deleted (trigger + no RLS policy)
--   * created_at, seq, prev_hash and hash are set by the server, not the client
--   * each family has its own hash chain, so tampering is detectable
--
-- Hash input (must match app/lib/domain/events/hash_chain.dart exactly):
--   prev_hash|seq|id|family_id|type|actor_id|ref_event_id|created_at_epoch_micros|payload
-- `payload` is canonical JSON text (sorted keys, compact) produced by the client
-- and stored verbatim, so both sides hash identical bytes.

create table public.events (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id),
  seq bigint not null,
  type text not null check (type in (
    'expense_created', 'expense_corrected', 'approved', 'disputed', 'marked_paid'
  )),
  actor_id uuid not null references auth.users (id),
  -- The expense this event is about: the id of its `expense_created` event.
  ref_event_id uuid references public.events (id),
  payload text not null,
  receipt_path text,
  prev_hash text not null,
  hash text not null,
  created_at timestamptz not null,
  unique (family_id, seq),
  constraint payload_is_json check (payload::jsonb is not null),
  constraint ref_required check ((type = 'expense_created') = (ref_event_id is null))
);
create index events_family_seq_idx on public.events (family_id, seq);
create index events_ref_idx on public.events (ref_event_id);

-- Fill server-controlled columns and extend the family's hash chain.
create function public.events_before_insert() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare
  last_seq bigint;
  last_hash text;
begin
  -- Serialise inserts per family so the chain has no forks.
  perform pg_advisory_xact_lock(hashtextextended(new.family_id::text, 0));

  select seq, hash into last_seq, last_hash
  from public.events
  where family_id = new.family_id
  order by seq desc
  limit 1;

  new.seq := coalesce(last_seq, 0) + 1;
  new.prev_hash := coalesce(last_hash, repeat('0', 64));
  new.created_at := clock_timestamp();
  new.hash := encode(
    digest(
      new.prev_hash || '|' || new.seq || '|' || new.id || '|' || new.family_id || '|' ||
      new.type || '|' || new.actor_id || '|' || coalesce(new.ref_event_id::text, '') || '|' ||
      (extract(epoch from new.created_at) * 1000000)::bigint || '|' || new.payload,
      'sha256'
    ),
    'hex'
  );
  return new;
end $$;

create trigger events_before_insert
  before insert on public.events
  for each row execute function public.events_before_insert();

-- Second guard behind RLS: refuse any change to existing rows, for every role.
create function public.events_block_mutation() returns trigger
language plpgsql as $$
begin
  raise exception 'events is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

create trigger events_no_update_delete
  before update or delete on public.events
  for each row execute function public.events_block_mutation();

create trigger events_no_truncate
  before truncate on public.events
  for each statement execute function public.events_block_mutation();
