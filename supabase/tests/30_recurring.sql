-- Recurring template tests. Run after 20_invites.sql (reuses u1/u2/u3 and the
-- t_assert / t_fails helpers). u1 + u2 share fid1; u3 is an outsider.

\set ON_ERROR_STOP on
\set u1 '11111111-1111-1111-1111-111111111111'
\set u2 '22222222-2222-2222-2222-222222222222'
\set u3 '33333333-3333-3333-3333-333333333333'

reset role;
select family_id as fid1 from public.family_members where user_id = :'u1' \gset
select id as child1 from public.children where family_id = :'fid1' limit 1 \gset
select id as child_other from public.children where family_id <> :'fid1' limit 1 \gset
select gen_random_uuid() as tid \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'u1', false);

-- A member creates a template (first row: template_id = id).
insert into public.recurring_templates
  (id, template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
values (:'tid', :'tid', :'fid1', :'u1', :'u1', 5000, 'USD', :'child1', 'school', 60, 'monthly', 31, '2026-12-10');
select public.t_assert((select seq from public.recurring_templates where id = :'tid') = 1, 'server sets seq');
select public.t_assert((select created_at from public.recurring_templates where id = :'tid') > now() - interval '1 minute', 'server sets created_at');

-- The other parent sees it; an outsider does not.
select set_config('request.jwt.claim.sub', :'u2', false);
select public.t_assert((select count(*) from public.recurring_templates) = 1, 'co-parent sees template');
select set_config('request.jwt.claim.sub', :'u3', false);
select public.t_assert((select count(*) from public.recurring_templates) = 0, 'outsider sees nothing');

-- Outsider cannot write into the family, nor replace its template.
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (%L, %L, %L, %L, 1, 'USD', %L, 'school', 50, 'weekly', 1, '2026-12-10')$f$, :'tid', :'fid1', :'u3', :'u3', :'child1'), 'outsider insert');

-- created_by must be the caller; payer must be a family member; child must belong to the family.
select set_config('request.jwt.claim.sub', :'u1', false);
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 1, 'USD', %L, 'school', 50, 'weekly', 1, '2026-12-10')$f$, :'fid1', :'u2', :'u1', :'child1'), 'spoofed created_by');
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 1, 'USD', %L, 'school', 50, 'weekly', 1, '2026-12-10')$f$, :'fid1', :'u1', :'u3', :'child1'), 'payer outside family');
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 1, 'USD', %L, 'school', 50, 'weekly', 1, '2026-12-10')$f$, :'fid1', :'u1', :'u1', :'child_other'), 'child of another family');

-- Value checks.
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 1, 'USD', %L, 'school', 50, 'weekly', 8, '2026-12-10')$f$, :'fid1', :'u1', :'u1', :'child1'), 'weekly day 8');
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 0, 'USD', %L, 'school', 50, 'monthly', 5, '2026-12-10')$f$, :'fid1', :'u1', :'u1', :'child1'), 'zero amount');
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 5, 'USD', %L, 'school', 50, 'monthly', 32, '2026-12-10')$f$, :'fid1', :'u1', :'u1', :'child1'), 'monthly day 32');

-- Continuing an unknown template is refused.
select public.t_fails(format($f$insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
  values (gen_random_uuid(), %L, %L, %L, 5, 'USD', %L, 'school', 50, 'monthly', 5, '2026-12-10')$f$, :'fid1', :'u1', :'u1', :'child1'), 'unknown template_id (not equal to id)');

-- The other parent can replace, then end it: new rows, latest seq wins.
select set_config('request.jwt.claim.sub', :'u2', false);
insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date)
values (:'tid', :'fid1', :'u2', :'u1', 6000, 'USD', :'child1', 'school', 60, 'monthly', 15, '2026-12-10');
insert into public.recurring_templates
  (template_id, family_id, created_by, payer_id, amount_minor, currency, child_id, category, payer_share_percent, cadence, day, start_date, ended)
values (:'tid', :'fid1', :'u2', :'u1', 6000, 'USD', :'child1', 'school', 60, 'monthly', 15, '2026-12-10', true);
select public.t_assert((select count(*) from public.recurring_templates where template_id = :'tid') = 3, 'three entries kept');
select public.t_assert((select ended from public.recurring_templates where template_id = :'tid' order by seq desc limit 1), 'latest entry ends it');
select public.t_assert((select max(seq) from public.recurring_templates) = 3, 'seq increments');

-- No update or delete, for members or the table owner.
select public.t_fails(format('update public.recurring_templates set amount_minor = 1 where template_id = %L', :'tid'), 'member update');
select public.t_fails(format('delete from public.recurring_templates where template_id = %L', :'tid'), 'member delete');
reset role;
select public.t_fails(format('update public.recurring_templates set amount_minor = 1 where template_id = %L', :'tid'), 'owner update');
select public.t_fails(format('delete from public.recurring_templates where template_id = %L', :'tid'), 'owner delete');
select 'RECURRING TESTS PASSED' as result;
