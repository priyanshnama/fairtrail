-- Setup for the concurrency check in run_local.sh: a free family at 4 of 5
-- receipts. Prints only the family id.
\set u1 '11111111-1111-1111-1111-111111111111'
\o /dev/null
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
select public.create_family(50::smallint, array['Con']) as cf \gset
select public.t_log(:'cf', :'u1', true);
select public.t_log(:'cf', :'u1', true);
select public.t_log(:'cf', :'u1', true);
select public.t_log(:'cf', :'u1', true);
\o
select :'cf';
