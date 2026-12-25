-- Account deletion tests. Run after 60_certificates.sql (reuses t_assert /
-- t_fails and the t_log / t_follow helpers from 50_plans.sql). Any failure
-- raises an error. These tests use their own users so earlier families stay
-- as they are:
--   d1 + d2 share family fa          d3 is alone in fb
--   d4 is alone in fc (never deleted: the "other family" that must not change)
--   d5 has no family                 d6 + d7 share fe, and d7 is also alone in ff
--   c1 + c2 share a family that run_local.sh uses for the concurrency check

\set ON_ERROR_STOP on
-- Quiet the "truncate cascades to ..." notices from the refused truncates.
set client_min_messages = warning;
\set d1 'd1000000-0000-4000-8000-000000000001'
\set d2 'd2000000-0000-4000-8000-000000000002'
\set d3 'd3000000-0000-4000-8000-000000000003'
\set d4 'd4000000-0000-4000-8000-000000000004'
\set d5 'd5000000-0000-4000-8000-000000000005'
\set d6 'd6000000-0000-4000-8000-000000000006'
\set d7 'd7000000-0000-4000-8000-000000000007'
\set c1 'c1000000-0000-4000-8000-000000000001'
\set c2 'c2000000-0000-4000-8000-000000000002'

reset role;

-- Like t_fails, but the error must also contain `pattern`, so a typo or the
-- wrong kind of refusal does not count as a pass.
create function public.t_fails_like(stmt text, pattern text, msg text) returns void
language plpgsql as $$
declare m text;
begin
  begin
    execute stmt;
  exception when others then
    m := sqlerrm;
  end;
  if m is null then raise exception 'EXPECTED FAILURE did not happen: %', msg; end if;
  if position(pattern in m) = 0 then raise exception 'WRONG FAILURE for "%": %', msg, m; end if;
end $$;

-- True when the family has entries numbered 1..n with no gap, each linked to
-- the one before, and every stored hash equals an independent recomputation.
create function public.t_chain_ok(fid uuid) returns boolean
language sql as $$
  select coalesce(bool_and(
    e.seq = e.rn
    and e.prev_hash = coalesce(e.hash_before, repeat('0', 64))
    and e.hash = encode(extensions.digest(
      e.prev_hash || '|' || e.seq || '|' || e.id || '|' || e.family_id || '|' || e.type || '|' || e.actor_id || '|' ||
      coalesce(e.ref_event_id::text, '') || '|' || (extract(epoch from e.created_at) * 1000000)::bigint || '|' || e.payload,
      'sha256'), 'hex')
  ), false)
  from (
    select ev.*, row_number() over (order by ev.seq) as rn, lag(ev.hash) over (order by ev.seq) as hash_before
    from public.events ev where ev.family_id = fid
  ) e
$$;

-- How many rows each table holds for one family.
create function public.t_family_rows(fid uuid) returns jsonb
language sql as $$
  select jsonb_build_object(
    'families', (select count(*) from public.families where id = fid),
    'members', (select count(*) from public.family_members where family_id = fid),
    'events', (select count(*) from public.events where family_id = fid),
    'templates', (select count(*) from public.recurring_templates where family_id = fid),
    'children', (select count(*) from public.children where family_id = fid),
    'invites', (select count(*) from public.invites where family_id = fid),
    'entitlements', (select count(*) from public.family_entitlements where family_id = fid),
    'outbox', (select count(*) from public.notification_outbox where family_id = fid),
    'certificates', (select count(*) from public.record_certificates where family_id = fid)
  )
$$;

-- A monthly template for the family's first child, paid by `who`.
create function public.t_template(fid uuid, who uuid) returns void
language plpgsql as $$
declare tid uuid := gen_random_uuid();
begin
  insert into public.recurring_templates
    (id, template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (tid, tid, fid, who, who, 5000, 'USD',
          (select c.id from public.children c where c.family_id = fid order by c.created_at limit 1),
          'school', 60, 'monthly', 1, '2026-12-10');
end $$;

insert into auth.users (id, raw_user_meta_data) values
  (:'d1', '{"display_name":"Del One"}'),
  (:'d2', '{"display_name":"Del Two"}'),
  (:'d3', '{"display_name":"Del Three"}'),
  (:'d4', '{"display_name":"Del Four"}'),
  (:'d5', '{"display_name":"Del Five"}'),
  (:'d6', '{"display_name":"Del Six"}'),
  (:'d7', '{"display_name":"Del Seven"}'),
  (:'c1', '{"display_name":"Race One"}'),
  (:'c2', '{"display_name":"Race Two"}');

-- ---------------------------------------------------------------------------
-- Setup.
-- ---------------------------------------------------------------------------
-- fa: d1 creates it, d2 joins. Both have a phone token, so entries queue
-- notifications. One more invite is left open.
set role authenticated;
select set_config('request.jwt.claim.sub', :'d1', false);
select public.create_family(50::smallint, array['Ada']) as fa \gset
insert into public.invites (family_id, created_by) values (:'fa', :'d1') returning token as fa_tok \gset
select public.register_device_token('tok-d1');
select set_config('request.jwt.claim.sub', :'d2', false);
select public.accept_invite(:'fa_tok');
select public.register_device_token('tok-d2');
insert into public.invites (family_id, created_by) values (:'fa', :'d2');

select set_config('request.jwt.claim.sub', :'d1', false);
select public.t_log(:'fa', :'d1', true) as fa_e1 \gset
select public.t_template(:'fa', :'d1');
select set_config('request.jwt.claim.sub', :'d2', false);
select public.t_follow(:'fa', :'d2', 'approved', :'fa_e1', false);
select public.t_log(:'fa', :'d2', false) as fa_e2 \gset
select set_config('request.jwt.claim.sub', :'d1', false);
select public.t_follow(:'fa', :'d1', 'disputed', :'fa_e2', false);
select public.t_follow(:'fa', :'d1', 'expense_corrected', :'fa_e1', false);

-- fb: d3 alone, with an open invite, receipts and a template.
select set_config('request.jwt.claim.sub', :'d3', false);
select public.create_family(50::smallint, array['Bea']) as fb \gset
insert into public.invites (family_id, created_by) values (:'fb', :'d3') returning token as fb_tok \gset
select public.t_log(:'fb', :'d3', true) as fb_e1 \gset
select public.t_follow(:'fb', :'d3', 'marked_paid', :'fb_e1', false);
select public.t_log(:'fb', :'d3', true);
select public.t_template(:'fb', :'d3');

-- fc: d4 alone. The same kinds of rows as fb; none of them may change.
select set_config('request.jwt.claim.sub', :'d4', false);
select public.create_family(50::smallint, array['Cal']) as fc \gset
insert into public.invites (family_id, created_by) values (:'fc', :'d4');
select public.t_log(:'fc', :'d4', true) as fc_e1 \gset
select public.t_follow(:'fc', :'d4', 'marked_paid', :'fc_e1', false);
select public.t_template(:'fc', :'d4');

-- fe: d6 + d7. ff: d7 alone.
select set_config('request.jwt.claim.sub', :'d6', false);
select public.create_family(50::smallint, array['Eli']) as fe \gset
insert into public.invites (family_id, created_by) values (:'fe', :'d6') returning token as fe_tok \gset
select public.t_log(:'fe', :'d6', false) as fe_e1 \gset
select set_config('request.jwt.claim.sub', :'d7', false);
select public.accept_invite(:'fe_tok');
select public.t_follow(:'fe', :'d7', 'approved', :'fe_e1', false);
select public.create_family(50::smallint, array['Fay']) as ff \gset
select public.t_log(:'ff', :'d7', true);

-- The server-written rows: a purchase, a queued notification and certificates.
reset role;
insert into public.family_entitlements (family_id, purchase_token, product_id, state, expires_at, purchased_by) values
  (:'fa', 'tok-del-fa', 'pro_monthly', 'expired', now() - interval '1 day', :'d1'),
  (:'fb', 'tok-del-fb', 'pro_monthly', 'active', now() + interval '30 days', :'d3'),
  (:'fc', 'tok-del-fc', 'pro_monthly', 'active', now() + interval '30 days', :'d4');
insert into public.notification_outbox (recipient_id, family_id, event_id, expense_id, kind) values
  (:'d3', :'fb', :'fb_e1', :'fb_e1', 'expense_created'),
  (:'d4', :'fc', :'fc_e1', :'fc_e1', 'expense_created');
insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
values (gen_random_uuid(), :'fa', 5, (public.record_head(:'fa') ->> 'hash'), 1, 2, 3, 'k1', 'sig-fa', :'d1')
returning id as fa_cert \gset
insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
values (gen_random_uuid(), :'fb', 3, (public.record_head(:'fb') ->> 'hash'), 1, 2, 3, 'k1', 'sig-fb', :'d3')
returning id as fb_cert \gset
insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
values (gen_random_uuid(), :'fc', 2, (public.record_head(:'fc') ->> 'hash'), 1, 2, 3, 'k1', 'sig-fc', :'d4')
returning id as fc_cert \gset
insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
values (gen_random_uuid(), :'fc', 2, (public.record_head(:'fc') ->> 'hash'), 1, 2, 4, 'k1', 'sig-fc-2', :'d4')
returning id as fc_cert2 \gset

-- What must still be there afterwards.
create temp table fa_events as select * from public.events where family_id = :'fa';
create temp table fa_templates as select * from public.recurring_templates where family_id = :'fa';
create temp table fc_events as select * from public.events where family_id = :'fc';
select public.t_family_rows(:'fa')::text as fa_rows \gset
select public.t_family_rows(:'fc')::text as fc_rows \gset
select (to_jsonb(c) - 'family_id' - 'issued_by')::text as fb_cert_rest from public.record_certificates c where c.id = :'fb_cert' \gset

select public.t_assert((select count(*) from fa_events) = 5, 'setup: fa has five entries');
select public.t_assert((public.t_family_rows(:'fa') ->> 'outbox')::int = 4, 'setup: fa has queued notifications');
select public.t_assert(public.t_chain_ok(:'fa'), 'setup: fa chain verifies');
select public.t_assert(
  public.t_family_rows(:'fb') = '{"families":1,"members":1,"events":3,"templates":1,"children":1,"invites":1,"entitlements":1,"outbox":1,"certificates":1}',
  'setup: fb has a row in every table');

-- ---------------------------------------------------------------------------
-- Nobody but the service role can run the new functions.
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'d1', false);
select public.t_fails_like(format('select public.prepare_account_deletion(%L)', :'d1'),
  'permission denied', 'member cannot call prepare_account_deletion');
select public.t_fails_like(format('select public.erase_account_data(%L, %L)', :'d1', '{}'),
  'permission denied', 'member cannot call erase_account_data');
select public.t_fails_like(format('select public.purge_family(%L)', :'fa'),
  'permission denied', 'member cannot call purge_family');
set role anon;
select public.t_fails_like(format('select public.prepare_account_deletion(%L)', :'d1'),
  'permission denied', 'anon cannot call prepare_account_deletion');
select public.t_fails_like(format('select public.erase_account_data(%L, %L)', :'d1', '{}'),
  'permission denied', 'anon cannot call erase_account_data');
select public.t_fails_like(format('select public.purge_family(%L)', :'fa'),
  'permission denied', 'anon cannot call purge_family');

-- ---------------------------------------------------------------------------
-- The ledger is still append-only for everyone.
-- ---------------------------------------------------------------------------
-- A member has no DELETE or UPDATE at all, and setting the erase flag
-- themselves changes nothing.
set role authenticated;
select set_config('request.jwt.claim.sub', :'d1', false);
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fa'),
  'permission denied', 'member DELETE on events');
select public.t_fails_like(format($f$update public.events set payload = '{}' where family_id = %L$f$, :'fa'),
  'permission denied', 'member UPDATE on events');
select public.t_fails_like(format('delete from public.recurring_templates where family_id = %L', :'fa'),
  'permission denied', 'member DELETE on recurring_templates');
select set_config('fairtrail.purge_family', :'fa', false);
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fa'),
  'permission denied', 'member DELETE on events with the erase flag set');
select public.t_fails_like(format('delete from public.recurring_templates where family_id = %L', :'fa'),
  'permission denied', 'member DELETE on recurring_templates with the erase flag set');
select set_config('fairtrail.purge_family', '', false);

-- The table owner and the service role are stopped by the trigger.
reset role;
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fa'),
  'append-only', 'owner DELETE on events');
select public.t_fails_like(format($f$update public.events set payload = '{}' where family_id = %L$f$, :'fa'),
  'append-only', 'owner UPDATE on events');
-- (CASCADE, so the refusal comes from the trigger and not from a foreign key.)
select public.t_fails_like('truncate public.events cascade', 'append-only', 'owner TRUNCATE on events');
select public.t_fails_like(format('delete from public.recurring_templates where family_id = %L', :'fa'),
  'append-only', 'owner DELETE on recurring_templates');
select public.t_fails_like(format('update public.recurring_templates set amount_minor = 1 where family_id = %L', :'fa'),
  'append-only', 'owner UPDATE on recurring_templates');
set role service_role;
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fa'),
  'append-only', 'service role DELETE on events');
select public.t_fails_like(format($f$update public.events set payload = '{}' where family_id = %L$f$, :'fa'),
  'append-only', 'service role UPDATE on events');

-- Even with the erase flag naming the family: no delete while it has members,
-- and never an UPDATE or a TRUNCATE.
reset role;
select set_config('fairtrail.purge_family', :'fa', false);
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fa'),
  'append-only', 'flag set, family has members: DELETE on events');
select public.t_fails_like(format('delete from public.recurring_templates where family_id = %L', :'fa'),
  'append-only', 'flag set, family has members: DELETE on recurring_templates');
select public.t_fails_like(format($f$update public.events set payload = '{}' where family_id = %L$f$, :'fa'),
  'append-only', 'flag set: UPDATE on events');
select public.t_fails_like(format('update public.recurring_templates set amount_minor = 1 where family_id = %L', :'fa'),
  'append-only', 'flag set: UPDATE on recurring_templates');
select public.t_fails_like('truncate public.events cascade', 'append-only', 'flag set: TRUNCATE on events');
select set_config('fairtrail.purge_family', '', false);

-- A family with no members (made here by hand, then rolled back): its entries
-- still cannot go without the flag, with the flag naming another family, or by
-- UPDATE.
begin;
delete from public.family_members where family_id = :'fb';
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fb'),
  'append-only', 'no members, no flag: DELETE on events');
select set_config('fairtrail.purge_family', :'fc', true);
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fb'),
  'append-only', 'no members, flag names another family: DELETE on events');
select public.t_fails_like(format('delete from public.recurring_templates where family_id = %L', :'fb'),
  'append-only', 'no members, flag names another family: DELETE on recurring_templates');
select set_config('fairtrail.purge_family', :'fb', true);
select public.t_fails_like(format($f$update public.events set payload = '{}' where family_id = %L$f$, :'fb'),
  'append-only', 'no members, flag set: UPDATE on events');
rollback;
select public.t_assert(coalesce(current_setting('fairtrail.purge_family', true), '') = '', 'the erase flag ends with its transaction');
select public.t_assert(public.t_family_rows(:'fa')::text = :'fa_rows', 'fa unchanged by every refused attempt');

-- purge_family refuses a family somebody still belongs to.
set role service_role;
select public.t_fails_like(format('select public.purge_family(%L)', :'fa'),
  'family_has_members', 'purge_family on a family with two members');
select public.t_fails_like(format('select public.purge_family(%L)', :'fc'),
  'family_has_members', 'purge_family on a family with one member');
select public.purge_family(gen_random_uuid());
reset role;
select public.t_assert(public.t_family_rows(:'fa')::text = :'fa_rows', 'fa intact after the refused purge');
select public.t_assert(public.t_family_rows(:'fc')::text = :'fc_rows', 'fc intact after the refused purge');

-- ---------------------------------------------------------------------------
-- A parent leaves a two-parent family: the ledger stays whole.
-- ---------------------------------------------------------------------------
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d1') = '{}'::uuid[], 'a shared family is not listed for erasing');
reset role;
select public.t_assert((select count(*) from public.invites where family_id = :'fa' and accepted_at is null) = 1,
  'a shared family keeps its open invite');

set role service_role;
select public.erase_account_data(:'d1', '{}') as left1 \gset
reset role;
select public.t_assert(:'left1'::jsonb = jsonb_build_object('erased', '[]'::jsonb, 'kept', jsonb_build_array(:'fa')),
  'd1 leaving reports fa as kept and nothing erased');
select public.t_assert((select count(*) from public.family_members where user_id = :'d1') = 0, 'd1 membership is gone');
select public.t_assert((select count(*) from public.family_members where family_id = :'fa' and user_id = :'d2') = 1, 'd2 is still a member');
select public.t_assert(
  not exists (select * from fa_events except select * from public.events where family_id = :'fa')
  and not exists (select * from public.events where family_id = :'fa' except select * from fa_events),
  'every fa entry is exactly what it was (seq, hash, prev_hash, actor, payload)');
select public.t_assert(public.t_chain_ok(:'fa'), 'fa chain still verifies after d1 left');
select public.t_assert((select count(*) from public.events where family_id = :'fa' and actor_id = :'d1') = 3, 'entries keep d1 as their actor');
select public.t_assert(
  not exists (select * from fa_templates except select * from public.recurring_templates where family_id = :'fa')
  and not exists (select * from public.recurring_templates where family_id = :'fa' except select * from fa_templates),
  'fa recurring templates unchanged');
select public.t_assert(
  public.t_family_rows(:'fa') = :'fa_rows'::jsonb || '{"members":1}',
  'fa family row, children, invites and the rest remain; only the membership went');

-- The auth user can now be deleted; their profile and tokens go with it.
delete from auth.users where id = :'d1';
select public.t_assert((select count(*) from public.profiles where id = :'d1') = 0, 'd1 profile deleted with the auth user');
select public.t_assert((select count(*) from public.device_tokens where user_id = :'d1') = 0, 'd1 device tokens deleted with the auth user');
select public.t_assert(
  not exists (select * from fa_events except select * from public.events where family_id = :'fa'),
  'fa entries survive deleting the d1 auth user');
select public.t_assert(public.t_chain_ok(:'fa'), 'fa chain verifies after the d1 auth user is gone');
-- Kept rows still carry d1's id as a plain uuid; nothing was rewritten.
select public.t_assert((select created_by from public.families where id = :'fa') = :'d1', 'fa still records d1 as its creator');
select public.t_assert((select count(*) from public.invites where family_id = :'fa' and created_by = :'d1' and accepted_by = :'d2') = 1,
  'the accepted invite still records who sent and accepted it');
select public.t_assert((select count(*) from public.recurring_templates where family_id = :'fa' and created_by = :'d1' and payer_id = :'d1') = 1,
  'the template still records d1');
select public.t_assert((select purchased_by from public.family_entitlements where purchase_token = 'tok-del-fa') = :'d1',
  'the purchase record still records d1');
select public.t_assert((select family_id = :'fa' and issued_by = :'d1' from public.record_certificates where id = :'fa_cert'),
  'a kept family keeps its certificate as it was');

-- The other parent still reads everything and can keep writing.
set role authenticated;
select set_config('request.jwt.claim.sub', :'d2', false);
select public.t_assert((select count(*) from public.events where family_id = :'fa') = 5, 'd2 still reads every entry');
select public.t_assert((select count(*) from public.families where id = :'fa') = 1, 'd2 still reads the family');
select public.t_assert((select count(*) from public.children where family_id = :'fa') = 1, 'd2 still reads the child');
select public.t_assert((select count(*) from public.recurring_templates where family_id = :'fa') = 1, 'd2 still reads the template');
select public.t_assert((public.family_plan(:'fa') ->> 'plan') = 'free', 'd2 still reads the plan');
select public.t_log(:'fa', :'d2', false);
reset role;
select public.t_assert((select max(seq) from public.events where family_id = :'fa') = 6, 'd2 appends entry 6');
select public.t_assert(public.t_chain_ok(:'fa'), 'the chain continues unbroken after d1 left');

-- ---------------------------------------------------------------------------
-- The last parent leaves: the whole family is erased, nothing else is.
-- ---------------------------------------------------------------------------
-- Without the storage step first, nothing happens at all.
set role service_role;
select public.t_fails_like(format('select public.erase_account_data(%L, %L)', :'d3', '{}'),
  'family_not_prepared', 'erasing fb before its files were removed');
reset role;
select public.t_assert((select count(*) from public.family_members where user_id = :'d3') = 1, 'the refused erase left d3 a member');
select public.t_assert((public.t_family_rows(:'fb') ->> 'events')::int = 3, 'the refused erase left fb entries alone');

-- Step 1 lists fb and revokes its open invite, and only its.
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d3') = array[:'fb']::uuid[], 'fb is listed for erasing');
reset role;
select public.t_assert((select count(*) from public.invites where family_id = :'fb') = 0, 'fb open invite revoked');
select public.t_assert((select count(*) from public.invites where family_id = :'fc' and accepted_at is null) = 1, 'fc open invite untouched');
select public.t_assert((public.t_family_rows(:'fb') ->> 'events')::int = 3, 'listing does not touch entries');
set role authenticated;
select set_config('request.jwt.claim.sub', :'d5', false);
select public.t_fails_like(format('select public.accept_invite(%L)', :'fb_tok'), 'invite not found', 'nobody can join fb any more');
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d3') = array[:'fb']::uuid[], 'listing again gives the same answer');

-- Step 3, in one transaction. Afterwards the flag is off again.
begin;
select public.erase_account_data(:'d3', array[:'fb']::uuid[]) as left3 \gset
select public.t_assert(coalesce(current_setting('fairtrail.purge_family', true), '') = '', 'the erase flag is cleared before the function returns');
select public.t_fails_like(format('delete from public.events where family_id = %L', :'fc'),
  'append-only', 'same transaction, after the erase: DELETE on another family');
commit;
reset role;
select public.t_assert(:'left3'::jsonb = jsonb_build_object('erased', jsonb_build_array(:'fb'), 'kept', '[]'::jsonb),
  'd3 leaving reports fb as erased');
select public.t_assert((select count(*) from public.events where family_id = :'fb') = 0, 'no fb events remain');
select public.t_assert((select count(*) from public.recurring_templates where family_id = :'fb') = 0, 'no fb recurring templates remain');
select public.t_assert((select count(*) from public.children where family_id = :'fb') = 0, 'no fb children remain');
select public.t_assert((select count(*) from public.invites where family_id = :'fb') = 0, 'no fb invites remain');
select public.t_assert((select count(*) from public.family_entitlements where family_id = :'fb') = 0, 'no fb entitlements remain');
select public.t_assert((select count(*) from public.notification_outbox where family_id = :'fb') = 0, 'no fb notification rows remain');
select public.t_assert((select count(*) from public.family_members where family_id = :'fb') = 0, 'no fb members remain');
select public.t_assert((select count(*) from public.families where id = :'fb') = 0, 'the fb family row is gone');
select public.t_assert((select count(*) from public.events where actor_id = :'d3') = 0, 'no entry written by d3 remains anywhere');

-- Another family's rows are untouched.
select public.t_assert(public.t_family_rows(:'fc')::text = :'fc_rows', 'fc has every row it had');
select public.t_assert(
  not exists (select * from fc_events except select * from public.events where family_id = :'fc')
  and not exists (select * from public.events where family_id = :'fc' except select * from fc_events),
  'fc entries are exactly what they were');
select public.t_assert(public.t_chain_ok(:'fc'), 'fc chain verifies');

-- The auth user can be deleted, and running it all again is harmless.
delete from auth.users where id = :'d3';
select public.t_assert((select count(*) from public.profiles where id = :'d3') = 0, 'd3 profile deleted with the auth user');
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d3') = '{}'::uuid[], 'second run: nothing left to list');
select public.t_assert(public.erase_account_data(:'d3', '{}') = '{"erased":[],"kept":[]}'::jsonb, 'second run: nothing left to erase');
reset role;

-- ---------------------------------------------------------------------------
-- Certificates survive, with only their references cleared.
-- ---------------------------------------------------------------------------
select public.t_assert((select count(*) from public.record_certificates where id = :'fb_cert') = 1, 'fb certificate survives the erase');
select public.t_assert((select family_id is null and issued_by is null from public.record_certificates where id = :'fb_cert'),
  'fb certificate has family_id and issued_by cleared');
select public.t_assert(
  (select (to_jsonb(c) - 'family_id' - 'issued_by')::text from public.record_certificates c where c.id = :'fb_cert') = :'fb_cert_rest',
  'fb certificate fingerprint, dates and signature are unchanged');
select public.t_assert((select family_id = :'fc' and issued_by = :'d4' from public.record_certificates where id = :'fc_cert'),
  'fc certificate keeps its references');

-- Every other change is refused, for the owner and the service role.
select public.t_fails_like(format('update public.record_certificates set signature = %L where id = %L', 'x', :'fb_cert'),
  'append-only', 'editing a cleared certificate');
select public.t_fails_like(format('update public.record_certificates set family_id = %L where id = %L', :'fc', :'fb_cert'),
  'append-only', 'pointing a cleared certificate at another family');
select public.t_fails_like(format('update public.record_certificates set issued_by = %L where id = %L', :'d4', :'fb_cert'),
  'append-only', 'putting a user back on a cleared certificate');
select public.t_fails_like(format('update public.record_certificates set family_id = null where id = %L', :'fc_cert2'),
  'append-only', 'clearing only family_id');
select public.t_fails_like(format('update public.record_certificates set issued_by = null where id = %L', :'fc_cert2'),
  'append-only', 'clearing only issued_by');
select public.t_fails_like(format('update public.record_certificates set family_id = null, issued_by = null, signature = %L where id = %L', 'x', :'fc_cert2'),
  'append-only', 'clearing the references and editing the signature together');
select public.t_fails_like(format('update public.record_certificates set family_id = null, issued_by = null, head_seq = 9 where id = %L', :'fc_cert2'),
  'append-only', 'clearing the references and editing the count together');
select public.t_fails_like(format('update public.record_certificates set head_hash = repeat(%L, 64) where id = %L', 'a', :'fc_cert2'),
  'append-only', 'editing the fingerprint');
select public.t_fails_like(format('delete from public.record_certificates where id = %L', :'fb_cert'), 'append-only', 'deleting a cleared certificate');
select public.t_fails_like(format('delete from public.record_certificates where id = %L', :'fc_cert2'), 'append-only', 'deleting a certificate');
select public.t_fails_like('truncate public.record_certificates', 'append-only', 'truncating certificates');
set role service_role;
select public.t_fails_like(format('update public.record_certificates set signature = %L where id = %L', 'x', :'fc_cert2'),
  'append-only', 'service role editing a certificate');
select public.t_fails_like(format('delete from public.record_certificates where id = %L', :'fc_cert2'), 'append-only', 'service role deleting a certificate');
set role authenticated;
select set_config('request.jwt.claim.sub', :'d4', false);
select public.t_fails_like(format('update public.record_certificates set family_id = null, issued_by = null where id = %L', :'fc_cert2'),
  'permission denied', 'a member clearing a certificate');
reset role;
select public.t_assert((select count(*) from public.record_certificates where family_id = :'fc') = 2, 'fc certificates unchanged by every refused attempt');

-- ---------------------------------------------------------------------------
-- One user, two families: the shared one is kept, their own one is erased.
-- ---------------------------------------------------------------------------
create temp table fe_events as select * from public.events where family_id = :'fe';
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d7') = array[:'ff']::uuid[], 'only the family d7 is alone in is listed');
select public.erase_account_data(:'d7', array[:'ff']::uuid[]) as left7 \gset
reset role;
select public.t_assert(:'left7'::jsonb = jsonb_build_object('erased', jsonb_build_array(:'ff'), 'kept', jsonb_build_array(:'fe')),
  'd7 leaving erases ff and keeps fe');
select public.t_assert(not exists (select 1 from jsonb_each_text(public.t_family_rows(:'ff')) where value <> '0'), 'nothing of ff remains');
select public.t_assert(
  not exists (select * from fe_events except select * from public.events where family_id = :'fe')
  and (select count(*) from public.events where family_id = :'fe') = (select count(*) from fe_events),
  'fe entries are exactly what they were');
select public.t_assert(public.t_chain_ok(:'fe'), 'fe chain verifies after d7 left');
select public.t_assert((select count(*) from public.family_members where family_id = :'fe' and user_id = :'d6') = 1, 'd6 is still in fe');
delete from auth.users where id = :'d7';

-- ---------------------------------------------------------------------------
-- The parent who stayed leaves later: now the family goes, including the
-- entries written by the parent whose account is long gone.
-- ---------------------------------------------------------------------------
set role service_role;
select public.t_assert(public.prepare_account_deletion(:'d2') = array[:'fa']::uuid[], 'fa is listed once d2 is its last parent');
select public.t_assert(
  public.erase_account_data(:'d2', array[:'fa']::uuid[]) = jsonb_build_object('erased', jsonb_build_array(:'fa'), 'kept', '[]'::jsonb),
  'd2 leaving erases fa');
reset role;
select public.t_assert(not exists (select 1 from jsonb_each_text(public.t_family_rows(:'fa')) where value <> '0'), 'nothing of fa remains');
select public.t_assert((select count(*) from public.events where actor_id in (:'d1', :'d2')) = 0, 'no entry by d1 or d2 remains');
select public.t_assert((select family_id is null and issued_by is null and signature = 'sig-fa' from public.record_certificates where id = :'fa_cert'),
  'the fa certificate survives with its references cleared');
delete from auth.users where id = :'d2';
select public.t_assert(public.t_family_rows(:'fc')::text = :'fc_rows', 'fc still has every row it had');

-- ---------------------------------------------------------------------------
-- Left for run_local.sh: a two-parent family whose parents delete at once.
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'c1', false);
select public.create_family(50::smallint, array['Rae']) as fr \gset
insert into public.invites (family_id, created_by) values (:'fr', :'c1') returning token as fr_tok \gset
select public.t_log(:'fr', :'c1', true);
select set_config('request.jwt.claim.sub', :'c2', false);
select public.accept_invite(:'fr_tok');
select public.t_log(:'fr', :'c2', false);

reset role;
select 'ACCOUNT DELETION TESTS PASSED' as result;
