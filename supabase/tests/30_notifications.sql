-- Notification tests. Run after 10_ledger_integrity.sql and 20_invites.sql.
-- u1 + u2 share fid1. u3 is an outsider. u4 has a solo family (fid2).

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'
\set u2 '22222222-2222-2222-2222-222222222222'
\set u3 '33333333-3333-3333-3333-333333333333'
\set u4 '44444444-4444-4444-4444-444444444444'

reset role;
select family_id as fid1 from public.family_members where user_id = :'u1' \gset
select family_id as fid2 from public.family_members where user_id = :'u4' \gset
select count(*) as outbox_before from public.notification_outbox \gset

-- ---- device_tokens RLS --------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'u2', false);
select public.register_device_token('tok-u2');
select public.t_assert((select count(*) from public.device_tokens) = 1, 'u2 sees own token');

select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_assert((select count(*) from public.device_tokens) = 0, 'u1 cannot see u2 token');
select public.t_fails($$insert into public.device_tokens (token, user_id) values ('x', '22222222-2222-2222-2222-222222222222')$$, 'insert token for another user');
delete from public.device_tokens where token = 'tok-u2';
reset role; select public.t_assert((select count(*) from public.device_tokens where token = 'tok-u2') = 1, 'u1 cannot delete u2 token');
set role authenticated;
select set_config('request.jwt.claim.sub', '', false);
select public.t_fails($$select public.register_device_token('anon-tok')$$, 'anonymous register');

-- A token moves to whoever registers it last (shared phone).
select set_config('request.jwt.claim.sub', :'u3', false);
select public.register_device_token('tok-shared');
select set_config('request.jwt.claim.sub', :'u2', false);
select public.register_device_token('tok-shared');
select public.t_assert((select count(*) from public.device_tokens where token = 'tok-shared') = 1, 'shared token moved to u2');
select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_assert((select count(*) from public.device_tokens) = 0, 'u3 lost the shared token');

-- Clients cannot read the outbox.
select public.t_fails($$select * from public.notification_outbox$$, 'client reading outbox');

-- ---- Outbox rows from events ---------------------------------------------------
-- u1 logs an expense: u2 (has a token) is notified.
select set_config('request.jwt.claim.sub', :'u1', false);
select gen_random_uuid() as exp_id \gset
insert into public.events (id, family_id, type, actor_id, payload, prev_hash, hash, created_at)
values (:'exp_id', :'fid1', 'expense_created', :'u1', '{"amount_minor":5000}', '', '', now());

reset role;
select public.t_assert((select count(*) from public.notification_outbox) = :outbox_before + 1, 'one outbox row for new expense');
select public.t_assert((select recipient_id from public.notification_outbox where event_id = :'exp_id') = :'u2', 'recipient is the other parent');
select public.t_assert((select expense_id from public.notification_outbox where event_id = :'exp_id') = :'exp_id', 'expense id is the event itself');
select public.t_assert((select to_jsonb(o)::text from public.notification_outbox o where event_id = :'exp_id') not like '%5000%', 'outbox holds no amount');

-- u2 disputes with a reason, then approves-like events for the other types.
set role authenticated;
select set_config('request.jwt.claim.sub', :'u2', false);
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'disputed', :'u2', :'exp_id', '{"reason":"wrong amount"}', '', '', now());
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'disputed', :'u2', :'exp_id', '{"reason":"  "}', '', '', now());

-- u1 has no token yet, so u2's events produce no rows.
reset role;
select public.t_assert((select count(*) from public.notification_outbox) = :outbox_before + 1, 'no row when recipient has no token');

set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.register_device_token('tok-u1');
select set_config('request.jwt.claim.sub', :'u2', false);
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'disputed', :'u2', :'exp_id', '{"reason":"wrong amount"}', '', '', now());
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'disputed', :'u2', :'exp_id', '{}', '', '', now());
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'approved', :'u2', :'exp_id', '{}', '', '', now());
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'marked_paid', :'u2', :'exp_id', '{}', '', '', now());
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'expense_corrected', :'u2', :'exp_id', '{"amount_minor":1}', '', '', now());

reset role;
select public.t_assert((select count(*) from public.notification_outbox where recipient_id = :'u1') = 4, 'four notifications to u1; corrections are not notified');
select public.t_assert((select has_reason from public.notification_outbox where recipient_id = :'u1' and kind = 'disputed' order by created_at limit 1), 'dispute with reason flagged');
select public.t_assert(not (select has_reason from public.notification_outbox where recipient_id = :'u1' and kind = 'disputed' order by created_at desc limit 1), 'dispute without reason not flagged');
select public.t_assert((select to_jsonb(o)::text from public.notification_outbox o where kind = 'disputed' and has_reason limit 1) not like '%wrong amount%', 'outbox does not hold the reason text');

-- Solo family: no other member, no rows.
select count(*) as outbox_mid from public.notification_outbox \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'u4', false);
select public.register_device_token('tok-u4');
insert into public.events (family_id, type, actor_id, payload, prev_hash, hash, created_at)
values (:'fid2', 'expense_created', :'u4', '{"amount_minor":100}', '', '', now());
reset role;
select public.t_assert((select count(*) from public.notification_outbox) = :outbox_mid, 'solo parent gets no notification');

-- A broken outbox must not block the ledger write.
alter table public.notification_outbox add constraint t_break check (false) not valid;
set role authenticated;
select set_config('request.jwt.claim.sub', :'u2', false);
select count(*) as ev_before from public.events \gset
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash, created_at)
values (:'fid1', 'approved', :'u2', :'exp_id', '{}', '', '', now());
select public.t_assert((select count(*) from public.events) = :ev_before + 1, 'ledger insert survives outbox failure');
reset role;
alter table public.notification_outbox drop constraint t_break;

-- Events stay append-only.
set role authenticated;
select public.t_fails($$update public.events set payload = '{}'$$, 'update events');
select public.t_fails($$delete from public.events$$, 'delete events');
reset role;
select 'NOTIFICATION TESTS PASSED' as result;
