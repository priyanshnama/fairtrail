-- Invite tests. Run after 10_ledger_integrity.sql (reuses its users, family
-- and the t_assert / t_fails helpers). Any failure raises an error.
-- u1 + u2 already share a family. u3 has none.

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'
\set u2 '22222222-2222-2222-2222-222222222222'
\set u3 '33333333-3333-3333-3333-333333333333'
\set u4 '44444444-4444-4444-4444-444444444444'
\set u5 '55555555-5555-5555-5555-555555555555'

reset role;
insert into auth.users (id, raw_user_meta_data) values
  (:'u4', '{"display_name":"Parent D"}'),
  (:'u5', '{"display_name":"Parent E"}');

select family_id as fid1 from public.family_members where user_id = :'u1' \gset

-- Invites default to a 7 day life.
set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);
insert into public.invites (family_id, created_by) values (:'fid1', :'u1') returning token as tok_full \gset
select public.t_assert(
  (select expires_at from public.invites where token = :'tok_full') between now() + interval '6 days 23 hours' and now() + interval '7 days 1 hour',
  'invite expires in 7 days');

-- A family with two parents cannot take a third.
select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_fails(format('select public.accept_invite(%L)', :'tok_full'), 'third parent');

-- An outsider cannot create invites for someone else's family.
select public.t_fails(format('insert into public.invites (family_id, created_by) values (%L, %L)', :'fid1', :'u3'), 'outsider creating an invite');

-- Not signed in: refused.
select set_config('request.jwt.claim.sub', '', false);
select public.t_fails(format('select public.accept_invite(%L)', :'tok_full'), 'anonymous accept');

-- u4 sets up a second family and invites someone.
select set_config('request.jwt.claim.sub', :'u4', false);
select public.create_family(50::smallint, array['Cy']) as fid2 \gset
insert into public.invites (family_id, created_by) values (:'fid2', :'u4') returning token as tok2 \gset

-- The creator cannot accept their own invite.
select public.t_fails(format('select public.accept_invite(%L)', :'tok2'), 'self accept');

-- Someone who already has a family cannot join another one.
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails(format('select public.accept_invite(%L)', :'tok2'), 'already in a family');

-- An expired invite is refused (expire it as the table owner).
reset role;
update public.invites set expires_at = now() - interval '1 day' where token = :'tok2';
set role authenticated;
select set_config('request.jwt.claim.sub', :'u5', false);
select public.t_fails(format('select public.accept_invite(%L)', :'tok2'), 'expired invite');

-- A fresh invite works for a newcomer, as parent B, and only once.
select set_config('request.jwt.claim.sub', :'u4', false);
insert into public.invites (family_id, created_by) values (:'fid2', :'u4') returning token as tok3 \gset
select set_config('request.jwt.claim.sub', :'u5', false);
select public.accept_invite(:'tok3') as joined \gset
select public.t_assert(:'joined' = :'fid2', 'joined the right family');
select public.t_assert(
  (select role from public.family_members where family_id = :'fid2' and user_id = :'u5') = 'parent_b',
  'joiner is parent_b');
select public.t_fails(format('select public.accept_invite(%L)', :'tok3'), 'reuse after joining');
select public.t_assert((select accepted_by from public.invites where token = :'tok3') = :'u5', 'accepted_by recorded');

\echo INVITE TESTS PASSED
