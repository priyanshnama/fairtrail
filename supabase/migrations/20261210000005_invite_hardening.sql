-- Invite links expire, and accepting one is stricter.
--
--   * an invite is valid for 7 days
--   * you cannot accept if you already belong to a family (this also stops the
--     creator accepting their own invite, and nobody ends up in two families)
--   * a family still holds at most two parents

alter table public.invites
  add column expires_at timestamptz not null default (now() + interval '7 days');

create or replace function public.accept_invite(invite_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  inv public.invites;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  select * into inv from public.invites
  where token = invite_token and accepted_at is null and expires_at > now()
  for update;
  if not found then
    raise exception 'invite not found, expired or already used';
  end if;

  if exists (select 1 from public.family_members where user_id = auth.uid()) then
    raise exception 'you already belong to a family';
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
