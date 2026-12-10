-- Recurring expense templates: append-only configuration, not ledger events.
--
-- A template says "this expense comes back every week/month". It never creates
-- ledger events by itself: the app reminds the payer, who confirms and saves
-- the expense through the normal flow (a plain `expense_created` event that may
-- carry `recurring_template_id` in its payload).
--
-- Like `events`, rows can only be inserted. Replacing or ending a template is a
-- new row with the same template_id; the row with the highest seq wins.
-- seq and created_at are set by the server.

create table public.recurring_templates (
  id uuid primary key default gen_random_uuid(),
  -- Logical template. The first row of a template has template_id = id.
  template_id uuid not null,
  family_id uuid not null references public.families (id),
  seq bigint not null,
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null,
  -- True on the row that ends the template.
  ended boolean not null default false,
  -- The parent who pays, and so gets the reminder.
  payer_id uuid not null references auth.users (id),
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null check (currency <> ''),
  child_id uuid not null references public.children (id),
  category text not null check (category <> ''),
  description text,
  -- Percent of the amount the payer bears.
  payer_share_percent smallint not null check (payer_share_percent between 0 and 100),
  cadence text not null check (cadence in ('weekly', 'monthly')),
  -- weekly: ISO weekday 1 (Mon) to 7 (Sun). monthly: 1 to 31 (short months use their last day).
  day smallint not null,
  -- First day occurrences may fall on.
  start_date date not null,
  unique (family_id, seq),
  constraint day_in_range check (
    (cadence = 'weekly' and day between 1 and 7)
    or (cadence = 'monthly' and day between 1 and 31)
  )
);
create index recurring_templates_family_idx on public.recurring_templates (family_id, seq);
create index recurring_templates_tid_idx on public.recurring_templates (template_id);

create function public.recurring_templates_before_insert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.family_id::text, 1));

  select coalesce(max(seq), 0) + 1 into new.seq
  from public.recurring_templates where family_id = new.family_id;
  new.created_at := clock_timestamp();

  if new.template_id = new.id then
    return new;
  end if;
  -- A replacement or end must continue a template of the same family.
  if not exists (
    select 1 from public.recurring_templates t
    where t.template_id = new.template_id and t.family_id = new.family_id
  ) then
    raise exception 'unknown recurring template';
  end if;
  return new;
end $$;

create trigger recurring_templates_before_insert
  before insert on public.recurring_templates
  for each row execute function public.recurring_templates_before_insert();

create function public.recurring_templates_block_mutation() returns trigger
language plpgsql as $$
begin
  raise exception 'recurring_templates is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

create trigger recurring_templates_no_update_delete
  before update or delete on public.recurring_templates
  for each row execute function public.recurring_templates_block_mutation();

alter table public.recurring_templates enable row level security;

create policy recurring_templates_select on public.recurring_templates
  for select to authenticated
  using (public.is_family_member(family_id));

create policy recurring_templates_insert on public.recurring_templates
  for insert to authenticated
  with check (
    public.is_family_member(family_id)
    and created_by = auth.uid()
    and exists (
      select 1 from public.family_members m
      where m.family_id = recurring_templates.family_id
        and m.user_id = recurring_templates.payer_id
    )
    and exists (
      select 1 from public.children c
      where c.id = recurring_templates.child_id
        and c.family_id = recurring_templates.family_id
    )
  );

revoke all on public.recurring_templates from anon, authenticated;
grant select, insert on public.recurring_templates to authenticated;
