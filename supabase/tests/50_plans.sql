-- Plan, limit and trial tests. Run after 40_recurring.sql (reuses u1/u2/u3 and
-- the t_assert / t_fails helpers). u1 owns the families made here; u2 is a
-- member of another family only; u3 is an outsider.

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'
\set u2 '22222222-2222-2222-2222-222222222222'
\set u3 '33333333-3333-3333-3333-333333333333'

reset role;

-- Logs an expense_created event as the caller (RLS applies), with or without a receipt.
create function public.t_log(fid uuid, actor uuid, receipt boolean) returns uuid
language plpgsql as $$
declare eid uuid := gen_random_uuid();
begin
  insert into public.events (id, family_id, type, actor_id, payload, receipt_path)
  values (eid, fid, 'expense_created', actor, '{"a":1}',
          case when receipt then fid::text || '/' || eid::text || '.jpg' end);
  return eid;
end $$;

-- Logs a follow-up event (approved, expense_corrected, ...) on an expense.
create function public.t_follow(fid uuid, actor uuid, kind text, ref uuid, receipt boolean) returns void
language plpgsql as $$
declare eid uuid := gen_random_uuid();
begin
  insert into public.events (id, family_id, type, actor_id, ref_event_id, payload, receipt_path)
  values (eid, fid, kind, actor, ref, '{"a":1}',
          case when receipt then fid::text || '/' || eid::text || '.jpg' end);
end $$;

set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);

-- ---------------------------------------------------------------------------
-- A fresh family is free with a clean slate.
-- ---------------------------------------------------------------------------
select public.create_family(50::smallint, array['Zed']) as pf \gset
select public.t_assert((public.family_plan(:'pf') ->> 'plan') = 'free', 'new family is free');
select public.t_assert((public.family_plan(:'pf') ->> 'receipts_used')::int = 0, 'no receipts used yet');
select public.t_assert((public.family_plan(:'pf') ->> 'receipts_limit')::int = 5, 'limit is 5');
select public.t_assert((public.family_plan(:'pf') ->> 'children')::int = 1, 'one child');
select public.t_assert((public.family_plan(:'pf') ->> 'can_start_trial')::boolean, 'trial available');

-- Four receipts, then the fifth is allowed.
select public.t_log(:'pf', :'u1', true) as first_exp \gset
select public.t_log(:'pf', :'u1', true);
select public.t_log(:'pf', :'u1', true);
select public.t_log(:'pf', :'u1', true);
select public.t_assert((public.family_plan(:'pf') ->> 'receipts_used')::int = 4, 'four used');
select public.t_log(:'pf', :'u1', true);
select public.t_assert((public.family_plan(:'pf') ->> 'receipts_used')::int = 5, 'fifth receipt allowed');

-- At the limit: a new expense is refused, with or without a photo.
select public.t_fails(format('select public.t_log(%L, %L, true)', :'pf', :'u1'), 'sixth receipt blocked');
select public.t_fails(format('select public.t_log(%L, %L, false)', :'pf', :'u1'), 'expense without photo blocked');

-- The block names its reason.
select set_config('app.pf', :'pf', false);
do $$ declare m text; begin
  begin
    perform public.t_log(current_setting('app.pf')::uuid, '11111111-1111-1111-1111-111111111111', true);
  exception when others then m := sqlerrm;
  end;
  if m is distinct from 'plan_limit_receipts' then raise exception 'wrong error: %', m; end if;
end $$;

-- Approve, dispute and mark paid are never blocked, for either parent.
select public.t_follow(:'pf', :'u1', 'approved', :'first_exp', false);
select public.t_follow(:'pf', :'u1', 'disputed', :'first_exp', false);
select public.t_follow(:'pf', :'u1', 'marked_paid', :'first_exp', false);

-- A correction without a receipt passes; one that adds a receipt is blocked.
select public.t_follow(:'pf', :'u1', 'expense_corrected', :'first_exp', false);
select public.t_fails(format('select public.t_follow(%L, %L, %L, %L, true)', :'pf', :'u1', 'expense_corrected', :'first_exp'),
  'correction with a new receipt blocked');

-- Only members can read the plan or start a trial.
select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_fails(format('select public.family_plan(%L)', :'pf'), 'outsider reads plan');
select public.t_fails(format('select public.start_trial(%L)', :'pf'), 'outsider starts trial');

-- Clients cannot touch the trial stamp or the purchase table.
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails(format('update public.families set trial_started_at = null where id = %L', :'pf'), 'reset trial stamp');
select public.t_fails(format($f$update public.families set trial_started_at = now() where id = %L$f$, :'pf'), 'set trial stamp');
update public.families set default_split_a = 40 where id = :'pf';
select public.t_assert((select default_split_a from public.families where id = :'pf') = 40, 'split still updatable');
select public.t_fails('select count(*) from public.family_entitlements', 'members cannot read entitlements');

-- A free family cannot add a second child.
select public.t_fails(format($f$insert into public.children (family_id, name) values (%L, 'Second')$f$, :'pf'), 'second child blocked');

-- ---------------------------------------------------------------------------
-- The trial unlocks everything, once.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', :'u1', false);
select public.start_trial(:'pf');
select public.t_assert((public.family_plan(:'pf') ->> 'plan') = 'trial', 'trial active');
select public.t_assert((public.family_plan(:'pf') ->> 'can_start_trial')::boolean = false, 'trial used');
select public.t_assert(
  (public.family_plan(:'pf') ->> 'trial_ends_at')::timestamptz between now() + interval '6 days 23 hours' and now() + interval '7 days 1 hour',
  'trial lasts 7 days');
select public.t_log(:'pf', :'u1', true);
select public.t_assert((public.family_plan(:'pf') ->> 'receipts_used')::int = 6, 'logging past 5 during trial');
select public.t_fails(format('select public.start_trial(%L)', :'pf'), 'second trial refused');
insert into public.children (family_id, name) values (:'pf', 'Second');
select public.t_assert((public.family_plan(:'pf') ->> 'children')::int = 2, 'trial allows a second child');

-- ---------------------------------------------------------------------------
-- Time-based behaviour, checked with the internal plan_status(as_of).
-- ---------------------------------------------------------------------------
reset role;
select public.t_assert((public.plan_status(:'pf', now() + interval '8 days') ->> 'plan') = 'free', 'free again after the trial');
select public.t_assert(
  (public.plan_status(:'pf', '2026-12-31 23:59:59+00') ->> 'resets_at')::timestamptz = '2027-01-01 00:00:00+00',
  'reset instant crosses the year end');
select public.t_assert(
  (public.plan_status(:'pf', (date_trunc('month', now() at time zone 'UTC') + interval '1 month') at time zone 'UTC' + interval '1 hour')
     ->> 'receipts_used')::int = 0,
  'a new month starts empty');

-- ---------------------------------------------------------------------------
-- Pro: a verified, unexpired entitlement lifts the limits.
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.create_family(50::smallint, array['Kit']) as pf2 \gset
select public.t_log(:'pf2', :'u1', true);
select public.t_log(:'pf2', :'u1', true);
select public.t_log(:'pf2', :'u1', true);
select public.t_log(:'pf2', :'u1', true);
select public.t_log(:'pf2', :'u1', true);
select public.t_fails(format('select public.t_log(%L, %L, true)', :'pf2', :'u1'), 'pf2 blocked at 5');

reset role;
insert into public.family_entitlements (family_id, purchase_token, product_id, state, expires_at)
values (:'pf2', 'tok-pending', 'pro_monthly', 'pending', now() + interval '30 days');
select public.t_assert((public.plan_status(:'pf2', now()) ->> 'plan') = 'free', 'pending purchase does not grant Pro');

insert into public.family_entitlements (family_id, purchase_token, product_id, state, expires_at)
values (:'pf2', 'tok-active', 'pro_monthly', 'active', now() + interval '30 days');
select public.t_assert((public.plan_status(:'pf2', now()) ->> 'plan') = 'pro', 'active purchase grants Pro');

set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_log(:'pf2', :'u1', true);
select public.t_assert((public.family_plan(:'pf2') ->> 'receipts_used')::int = 6, 'Pro logs past 5');
insert into public.children (family_id, name) values (:'pf2', 'Second');

-- A cancelled subscription keeps Pro until it expires; an expired one does not.
reset role;
update public.family_entitlements set state = 'canceled' where purchase_token = 'tok-active';
select public.t_assert((public.plan_status(:'pf2', now()) ->> 'plan') = 'pro', 'cancelled but unexpired stays Pro');
select public.t_assert((public.plan_status(:'pf2', now() + interval '31 days') ->> 'plan') = 'free', 'expired entitlement is free');
update public.family_entitlements set state = 'expired' where purchase_token = 'tok-active';
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails(format('select public.t_log(%L, %L, true)', :'pf2', :'u1'), 'blocked again after Pro lapses');
select public.t_follow(:'pf2', :'u1', 'approved', (select id from public.events where family_id = :'pf2' limit 1), false);

-- A purchase token backs only one family.
reset role;
select public.t_fails(format($f$insert into public.family_entitlements (family_id, purchase_token, product_id, state, expires_at)
  values (%L, 'tok-active', 'pro_yearly', 'active', now() + interval '1 day')$f$, :'pf'), 'token reused by another family');

-- ---------------------------------------------------------------------------
-- The month comes from the server clock, not from a client-supplied created_at.
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.create_family(50::smallint, array['Moe']) as pf3 \gset
insert into public.events (family_id, type, actor_id, payload, receipt_path, created_at)
values (:'pf3', 'expense_created', :'u1', '{"a":1}', :'pf3' || '/x.jpg', '2020-01-01');
select public.t_assert((public.family_plan(:'pf3') ->> 'receipts_used')::int = 1, 'client created_at is ignored');

-- ---------------------------------------------------------------------------
-- A family that already has several children keeps them but cannot add more.
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.create_family(50::smallint, array['One']) as pf4 \gset
reset role;
alter table public.children disable trigger children_a_plan_limit;
insert into public.children (family_id, name) values (:'pf4', 'Two'), (:'pf4', 'Three');
alter table public.children enable trigger children_a_plan_limit;
select public.t_assert((select count(*) from public.children where family_id = :'pf4') = 3, 'existing children untouched');
select public.t_fails(format($f$insert into public.children (family_id, name) values (%L, 'Four')$f$, :'pf4'), 'fourth child blocked');

select 'PLAN TESTS PASSED' as result;
