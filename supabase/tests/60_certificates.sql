-- Certificate table tests. Run after 50_plans.sql (reuses u1 and the helpers).

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'

reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.create_family(50::smallint, array['Cert']) as cf \gset
select public.t_log(:'cf', :'u1', false);
select public.t_log(:'cf', :'u1', false);

reset role;

-- record_head reports the chain end and the period, in epoch microseconds.
select public.t_assert((public.record_head(:'cf') ->> 'seq')::int = 2, 'head seq is the latest event');
select public.t_assert(
  (public.record_head(:'cf') ->> 'hash') = (select hash from public.events where family_id = :'cf' and seq = 2),
  'head hash is the latest event hash');
select public.t_assert(
  (public.record_head(:'cf') ->> 'period_start_micros')::bigint <= (public.record_head(:'cf') ->> 'period_end_micros')::bigint,
  'period runs forward');
select public.t_assert(public.record_head(gen_random_uuid()) is null, 'no events means no head');

-- A certificate row is stored once and can never change or disappear.
insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
values (gen_random_uuid(), :'cf', 2, (public.record_head(:'cf') ->> 'hash'), 1, 2, 3, 'k1', 'sig', :'u1')
returning id as cid \gset
select public.t_fails(format('update public.record_certificates set signature = %L where id = %L', 'x', :'cid'), 'update blocked');
select public.t_fails(format('delete from public.record_certificates where id = %L', :'cid'), 'delete blocked');
select public.t_fails('truncate public.record_certificates', 'truncate blocked');

-- Clients cannot read or write certificates, or call record_head.
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails('select count(*) from public.record_certificates', 'client read blocked');
select public.t_fails(format($f$insert into public.record_certificates
  (id, family_id, head_seq, head_hash, period_start_micros, period_end_micros, issued_at_micros, key_id, signature, issued_by)
  values (gen_random_uuid(), %L, 1, repeat('a', 64), 1, 2, 3, 'k1', 'sig', %L)$f$, :'cf', :'u1'), 'client insert blocked');
select public.t_fails(format('select public.record_head(%L)', :'cf'), 'client record_head blocked');

reset role;
select 'CERTIFICATE TESTS PASSED' as result;
