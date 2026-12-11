-- Plans, limits and the family trial.
--
-- A family is on one of three plans:
--   free   5 receipt photos per UTC calendar month, 1 child, no signed export
--   trial  everything in Pro, for 7 days, once per family (start_trial)
--   pro    a verified Google Play subscription (family_entitlements)
--
-- Limits are enforced here, in BEFORE INSERT triggers, so an old or modified
-- app cannot skip them. Reading history and approve/dispute/mark-paid are never
-- limited. See docs/plans/2026-12-11-2307-feat-freemium-signed-record-plan.md.

-- ---------------------------------------------------------------------------
-- Trial stamp. Clients may only change the default split on `families`, so the
-- stamp cannot be reset from the app.
-- ---------------------------------------------------------------------------
alter table public.families add column trial_started_at timestamptz;

revoke update on public.families from anon, authenticated;
grant update (default_split_a) on public.families to authenticated;

-- ---------------------------------------------------------------------------
-- Verified Pro purchases. Written only by service-role Edge Functions. No
-- client policy at all: members read plan state through family_plan() and never
-- see the purchase token.
-- ---------------------------------------------------------------------------
create table public.family_entitlements (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  purchase_token text not null unique,
  product_id text not null,
  -- 'canceled' means auto-renew is off; the family stays Pro until expires_at.
  state text not null check (state in ('active', 'canceled', 'pending', 'on_hold', 'expired')),
  expires_at timestamptz not null,
  purchased_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index family_entitlements_family_idx on public.family_entitlements (family_id);

alter table public.family_entitlements enable row level security;
revoke all on public.family_entitlements from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Plan state. plan_status is internal (triggers, tests, service role); clients
-- call family_plan, which adds the membership check.
-- ---------------------------------------------------------------------------
create function public.plan_status(fid uuid, as_of timestamptz) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  month_start timestamptz := date_trunc('month', as_of at time zone 'UTC') at time zone 'UTC';
  month_end timestamptz := (date_trunc('month', as_of at time zone 'UTC') + interval '1 month') at time zone 'UTC';
  trial_start timestamptz;
  pro_until timestamptz;
  trial_end timestamptz;
  plan text;
  used int;
  kids int;
begin
  select f.trial_started_at into trial_start from public.families f where f.id = fid;

  select max(e.expires_at) into pro_until
  from public.family_entitlements e
  where e.family_id = fid and e.state in ('active', 'canceled') and e.expires_at > as_of;

  trial_end := trial_start + interval '7 days';

  plan := case
    when pro_until is not null then 'pro'
    when trial_start is not null and trial_end > as_of then 'trial'
    else 'free'
  end;

  select count(*) into used
  from public.events ev
  where ev.family_id = fid
    and ev.type in ('expense_created', 'expense_corrected')
    and ev.receipt_path is not null
    and ev.created_at >= month_start
    and ev.created_at < month_end;

  select count(*) into kids from public.children c where c.family_id = fid;

  return jsonb_build_object(
    'plan', plan,
    'pro_until', pro_until,
    'trial_ends_at', case when trial_start is null then null else trial_end end,
    'can_start_trial', trial_start is null,
    'receipts_used', used,
    'receipts_limit', 5,
    'resets_at', month_end,
    'children', kids,
    'children_limit', 1
  );
end $$;

create function public.family_plan(fid uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_family_member(fid) then
    raise exception 'not a member of this family' using errcode = '42501';
  end if;
  return public.plan_status(fid, clock_timestamp());
end $$;

-- One trial per family, started by either parent, on the server clock.
create function public.start_trial(fid uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_family_member(fid) then
    raise exception 'not a member of this family' using errcode = '42501';
  end if;

  update public.families
  set trial_started_at = clock_timestamp()
  where id = fid and trial_started_at is null;
  if not found then
    raise exception 'trial_already_used';
  end if;

  return public.plan_status(fid, clock_timestamp());
end $$;

revoke all on function public.plan_status(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.family_plan(uuid) from public, anon;
revoke all on function public.start_trial(uuid) from public, anon;
grant execute on function public.family_plan(uuid) to authenticated;
grant execute on function public.start_trial(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Enforcement. Both triggers take the same per-family advisory lock as the hash
-- trigger before counting (the lock is re-entrant inside one transaction), and
-- take the month from the server clock, never from the row.
-- The name sorts before events_before_insert so this runs first.
-- ---------------------------------------------------------------------------
create function public.events_plan_limit() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  st jsonb;
begin
  if new.type not in ('expense_created', 'expense_corrected') then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(new.family_id::text, 0));
  st := public.plan_status(new.family_id, clock_timestamp());

  if st ->> 'plan' = 'free'
     and (st ->> 'receipts_used')::int >= (st ->> 'receipts_limit')::int
     and (new.type = 'expense_created' or new.receipt_path is not null) then
    raise exception 'plan_limit_receipts';
  end if;
  return new;
end $$;

create trigger events_a_plan_limit
  before insert on public.events
  for each row execute function public.events_plan_limit();

create function public.children_plan_limit() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  st jsonb;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.family_id::text, 1));
  st := public.plan_status(new.family_id, clock_timestamp());

  if st ->> 'plan' = 'free'
     and (st ->> 'children')::int >= (st ->> 'children_limit')::int then
    raise exception 'plan_limit_children';
  end if;
  return new;
end $$;

create trigger children_a_plan_limit
  before insert on public.children
  for each row execute function public.children_plan_limit();
