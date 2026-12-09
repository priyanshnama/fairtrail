-- Ledger integrity tests. Run after the migrations. Any failure raises an error.
-- Users: u1 = parent A, u2 = parent B, u3 = outsider.

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'
\set u2 '22222222-2222-2222-2222-222222222222'
\set u3 '33333333-3333-3333-3333-333333333333'

create function public.t_assert(cond boolean, msg text) returns void
language plpgsql as $$ begin
  if cond is not true then raise exception 'ASSERT FAILED: %', msg; end if;
end $$;

-- Succeeds only if the statement raises an error.
create function public.t_fails(stmt text, msg text) returns void
language plpgsql as $$ begin
  begin
    execute stmt;
  exception when others then
    return;
  end;
  raise exception 'EXPECTED FAILURE did not happen: %', msg;
end $$;

insert into auth.users (id, raw_user_meta_data) values
  (:'u1', '{"display_name":"Parent A"}'),
  (:'u2', '{"display_name":"Parent B"}'),
  (:'u3', '{"display_name":"Outsider"}');

select public.t_assert((select count(*) from public.profiles) = 3, 'profiles created on signup');

-- ---- Family setup as parent A ------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);

select public.create_family(60::smallint, array['Ava', 'Ben']) as fid \gset
select public.t_assert((select count(*) from public.children where family_id = :'fid') = 2, 'children created');
insert into public.invites (family_id, created_by) values (:'fid', :'u1');
select token as tok from public.invites where family_id = :'fid' \gset

-- Outsider cannot see the family or its invite.
select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_assert((select count(*) from public.families) = 0, 'outsider sees no families');
select public.t_assert((select count(*) from public.invites) = 0, 'outsider sees no invites');

-- Parent B joins; a used token cannot be reused.
select set_config('request.jwt.claim.sub', :'u2', false);
select public.accept_invite(:'tok');
select public.t_fails(format('select public.accept_invite(%L)', :'tok'), 'invite reuse');
select public.t_assert((select count(*) from public.family_members where family_id = :'fid') = 2, 'two members');

-- ---- Append events -----------------------------------------------------------
select set_config('request.jwt.claim.sub', :'u1', false);
select gen_random_uuid() as exp_id \gset

-- Client tries to forge server-controlled columns; the server overrides them.
insert into public.events (id, family_id, seq, type, actor_id, payload, prev_hash, hash, created_at)
values (:'exp_id', :'fid', 999, 'expense_created', :'u1',
        '{"amount_minor":5000,"category":"school","child_id":"c","currency":"USD","date":"2026-12-01","payer_share_percent":60}',
        'forged', 'forged', '2000-01-01');

select set_config('request.jwt.claim.sub', :'u2', false);
insert into public.events (family_id, type, actor_id, ref_event_id, payload, prev_hash, hash)
values (:'fid', 'approved', :'u2', :'exp_id', '{}', 'x', 'x');

select public.t_assert((select seq from public.events where id = :'exp_id') = 1, 'seq forced to 1');
select public.t_assert((select prev_hash from public.events where id = :'exp_id') = repeat('0', 64), 'genesis prev_hash');
select public.t_assert((select created_at from public.events where id = :'exp_id') > '2026-01-01', 'created_at is server time');
select public.t_assert(
  (select e2.prev_hash = e1.hash from public.events e1, public.events e2 where e1.seq = 1 and e2.seq = 2),
  'chain links event 2 to event 1');

-- Recompute hashes independently (same recipe the Dart code uses).
select public.t_assert(
  (select bool_and(hash = encode(extensions.digest(
      prev_hash || '|' || seq || '|' || id || '|' || family_id || '|' || type || '|' || actor_id || '|' ||
      coalesce(ref_event_id::text, '') || '|' || (extract(epoch from created_at) * 1000000)::bigint || '|' || payload,
      'sha256'), 'hex'))
   from public.events),
  'stored hashes match independent recomputation');

-- ---- Immutability --------------------------------------------------------------
select public.t_fails($$update public.events set payload = '{}'$$, 'authenticated UPDATE');
select public.t_fails($$delete from public.events$$, 'authenticated DELETE');
select public.t_fails($$truncate public.events$$, 'authenticated TRUNCATE');

-- ---- Authorisation / validation -------------------------------------------------
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, payload) values (%L, 'expense_created', %L, '{}')$q$, :'fid', :'u2'),
  'actor_id must be the caller');
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, ref_event_id, payload) values (%L, 'expense_created', %L, %L, '{}')$q$, :'fid', :'u1', :'exp_id'),
  'expense_created must not have a ref');
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, payload) values (%L, 'approved', %L, '{}')$q$, :'fid', :'u1'),
  'non-create events need a ref');
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, payload) values (%L, 'bogus', %L, '{}')$q$, :'fid', :'u1'),
  'unknown type');
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, payload) values (%L, 'expense_created', %L, 'not json')$q$, :'fid', :'u1'),
  'payload must be JSON');

select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_assert((select count(*) from public.events) = 0, 'outsider reads no events');
select public.t_fails(
  format($q$insert into public.events (family_id, type, actor_id, payload) values (%L, 'expense_created', %L, '{}')$q$, :'fid', :'u3'),
  'outsider cannot insert');

-- ---- Owner-level mutation is blocked too (trigger is the second guard) ---------
reset role;
select public.t_fails($$update public.events set payload = '{}'$$, 'superuser UPDATE');
select public.t_fails($$delete from public.events$$, 'superuser DELETE');
select public.t_fails($$truncate public.events$$, 'superuser TRUNCATE');

-- Hash test vector (copied into app/test/domain/hash_chain_test.dart).
select 'VECTOR ' || seq || E'\t' || id || E'\t' || family_id || E'\t' || type || E'\t' || actor_id || E'\t' ||
       coalesce(ref_event_id::text, '') || E'\t' || (extract(epoch from created_at) * 1000000)::bigint || E'\t' ||
       payload || E'\t' || prev_hash || E'\t' || hash as v
from public.events order by seq;

\echo ALL LEDGER TESTS PASSED
