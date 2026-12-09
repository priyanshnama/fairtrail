-- Row-level security and the few security-definer RPCs the app needs.
-- `events` gets SELECT and INSERT policies only. There is deliberately no
-- UPDATE or DELETE policy, and the trigger in the previous migration blocks both.

alter table public.profiles enable row level security;
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.children enable row level security;
alter table public.invites enable row level security;
alter table public.events enable row level security;

-- Membership check used by policies. Security definer avoids recursive RLS.
create function public.is_family_member(fid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.family_members
    where family_id = fid and user_id = auth.uid()
  );
$$;

-- profiles: your own, plus co-parents in a shared family.
create policy profiles_select on public.profiles for select to authenticated
  using (
    id = auth.uid()
    or exists (
      select 1 from public.family_members me
      join public.family_members other on other.family_id = me.family_id
      where me.user_id = auth.uid() and other.user_id = profiles.id
    )
  );
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- families: members read; members may change the default split for new expenses.
-- (Creation happens through create_family so the creator is added as a member.)
create policy families_select on public.families for select to authenticated
  using (public.is_family_member(id));
create policy families_update on public.families for update to authenticated
  using (public.is_family_member(id)) with check (public.is_family_member(id));

create policy members_select on public.family_members for select to authenticated
  using (public.is_family_member(family_id));

create policy children_select on public.children for select to authenticated
  using (public.is_family_member(family_id));
create policy children_insert on public.children for insert to authenticated
  with check (public.is_family_member(family_id));

create policy invites_select on public.invites for select to authenticated
  using (public.is_family_member(family_id));
create policy invites_insert on public.invites for insert to authenticated
  with check (public.is_family_member(family_id) and created_by = auth.uid());

-- events: read and append only.
create policy events_select on public.events for select to authenticated
  using (public.is_family_member(family_id));
create policy events_insert on public.events for insert to authenticated
  with check (
    public.is_family_member(family_id)
    and actor_id = auth.uid()
    and (
      ref_event_id is null
      or exists (
        select 1 from public.events e
        where e.id = events.ref_event_id
          and e.family_id = events.family_id
          and e.type = 'expense_created'
      )
    )
  );

-- Table privileges: no UPDATE/DELETE on events for any API role.
revoke all on public.events from anon, authenticated;
grant select, insert on public.events to authenticated;

-- create_family: creates the family, adds the caller as parent_a, adds children.
create function public.create_family(split_a smallint, child_names text[])
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  fid uuid;
  child text;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  insert into public.families (created_by, default_split_a)
  values (auth.uid(), split_a)
  returning id into fid;

  insert into public.family_members (family_id, user_id, role)
  values (fid, auth.uid(), 'parent_a');

  foreach child in array coalesce(child_names, '{}') loop
    insert into public.children (family_id, name) values (fid, trim(child));
  end loop;

  return fid;
end $$;

-- accept_invite: the second parent joins using a link token.
create function public.accept_invite(invite_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  inv public.invites;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  select * into inv from public.invites
  where token = invite_token and accepted_at is null
  for update;
  if not found then
    raise exception 'invite not found or already used';
  end if;

  if exists (
    select 1 from public.family_members
    where family_id = inv.family_id and role = 'parent_b'
  ) then
    raise exception 'family already has two parents';
  end if;

  insert into public.family_members (family_id, user_id, role)
  values (inv.family_id, auth.uid(), 'parent_b');

  update public.invites
  set accepted_by = auth.uid(), accepted_at = now()
  where id = inv.id;

  return inv.family_id;
end $$;

revoke all on function public.create_family(smallint, text[]) from public, anon;
revoke all on function public.accept_invite(text) from public, anon;
grant execute on function public.create_family(smallint, text[]) to authenticated;
grant execute on function public.accept_invite(text) to authenticated;
