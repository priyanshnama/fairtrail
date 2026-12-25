-- Account deletion (required by Google Play).
--
-- Deleting an account has two cases:
--   * Another parent is still in the family. The leaving parent's membership
--     goes (and, when the auth user is deleted, their profile and device
--     tokens). The shared ledger stays exactly as it is: every entry keeps the
--     leaving parent's user id, because that id is part of the entry's hash.
--     The id simply no longer leads to an account.
--   * They are the last parent. The whole family is erased: entries, recurring
--     templates, children, invites, purchase records and the family row.
--     This is the ONE exception to "events are never deleted". It is a
--     whole-family erase, it runs only inside purge_family() below, and only
--     the service role (the delete-account Edge Function) can call it. There is
--     still no way to delete or change a single entry.
--
-- Signed record certificates are kept in both cases. They hold a fingerprint,
-- a count, dates and a signature, so a PDF issued earlier still verifies; when
-- the family is erased their family and user references are cleared.
--
-- Order used by the delete-account Edge Function:
--   1. prepare_account_deletion(uid)     which families will be erased
--   2. remove those families' receipt files from storage
--   3. erase_account_data(uid, families) one transaction
--   4. delete the auth user (admin API)
-- Every step can be repeated, so a call that failed half way is finished by
-- calling again.

-- ---------------------------------------------------------------------------
-- 1. User ids on kept rows become plain uuids.
-- These foreign keys had no ON DELETE action, so they blocked deleting an auth
-- user who ever wrote an entry. No rows change; the columns keep their values
-- and their NOT NULL.
-- ---------------------------------------------------------------------------
alter table public.events drop constraint events_actor_id_fkey;
alter table public.recurring_templates drop constraint recurring_templates_created_by_fkey;
alter table public.recurring_templates drop constraint recurring_templates_payer_id_fkey;
alter table public.families drop constraint families_created_by_fkey;
alter table public.invites drop constraint invites_created_by_fkey;
alter table public.invites drop constraint invites_accepted_by_fkey;
alter table public.family_entitlements drop constraint family_entitlements_purchased_by_fkey;
alter table public.record_certificates drop constraint record_certificates_issued_by_fkey;

-- ---------------------------------------------------------------------------
-- 2. Certificates outlive the family.
-- Exactly one kind of UPDATE is allowed: clearing family_id and issued_by
-- together, with every other column unchanged. DELETE and TRUNCATE stay blocked.
-- ---------------------------------------------------------------------------
alter table public.record_certificates alter column family_id drop not null;
alter table public.record_certificates alter column issued_by drop not null;

create or replace function public.record_certificates_block_mutation() returns trigger
language plpgsql as $$
begin
  if tg_op = 'UPDATE' then
    if new.family_id is null and new.issued_by is null
       and (to_jsonb(new) - 'family_id' - 'issued_by') = (to_jsonb(old) - 'family_id' - 'issued_by') then
      return new;
    end if;
  end if;
  raise exception 'record_certificates is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

-- ---------------------------------------------------------------------------
-- 3. The whole-family erase carve-out in the append-only guards.
-- A row may be deleted only when BOTH hold:
--   * the transaction-local setting fairtrail.purge_family names that row's own
--     family (purge_family() sets it and clears it again), and
--   * that family has no members left.
-- So even a role that can set the flag cannot remove entries from a family
-- somebody still belongs to. UPDATE and TRUNCATE are refused as before.
-- App roles still have no DELETE privilege and no DELETE policy on either table.
-- ---------------------------------------------------------------------------
create or replace function public.events_block_mutation() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if nullif(current_setting('fairtrail.purge_family', true), '') = old.family_id::text
       and not exists (select 1 from public.family_members m where m.family_id = old.family_id) then
      return old;
    end if;
  end if;
  raise exception 'events is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

create or replace function public.recurring_templates_block_mutation() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if nullif(current_setting('fairtrail.purge_family', true), '') = old.family_id::text
       and not exists (select 1 from public.family_members m where m.family_id = old.family_id) then
      return old;
    end if;
  end if;
  raise exception 'recurring_templates is append-only: % is not allowed', tg_op
    using errcode = 'restrict_violation';
end $$;

-- ---------------------------------------------------------------------------
-- 4. prepare_account_deletion: the families that erase_account_data would
-- erase for this user, i.e. those where they are the only member. The Edge
-- Function removes these families' receipt files before any row is touched.
--
-- It also deletes those families' open (unaccepted) invites. Why: the receipt
-- files are removed before the rows, outside any transaction. If somebody
-- accepted an invite in between, they would join a family whose photos are
-- already gone. With no open invite left, nobody can join. The invites are
-- deleted first and the member count is read afterwards on purpose: an
-- accept_invite that is already running holds its invite row, so the delete
-- waits for it, and the count then sees the new member and leaves the family
-- out of the result.
-- Nothing else changes, and calling it again gives the same answer.
-- ---------------------------------------------------------------------------
create function public.prepare_account_deletion(uid uuid) returns uuid[]
language plpgsql security definer set search_path = public as $$
declare
  result uuid[];
begin
  if uid is null then
    raise exception 'uid is required';
  end if;

  delete from public.invites i
  where i.accepted_at is null
    and exists (
      select 1 from public.family_members me
      where me.family_id = i.family_id and me.user_id = uid
    )
    and not exists (
      select 1 from public.family_members other
      where other.family_id = i.family_id and other.user_id <> uid
    );

  select coalesce(array_agg(me.family_id order by me.family_id), '{}') into result
  from public.family_members me
  where me.user_id = uid
    and not exists (
      select 1 from public.family_members other
      where other.family_id = me.family_id and other.user_id <> uid
    );
  return result;
end $$;

-- ---------------------------------------------------------------------------
-- 5. purge_family: erases one family that has no members left. Refuses any
-- family that still has a member. A family that does not exist is a no-op, so
-- a repeated call is harmless.
-- The family row is locked first: an invite being accepted or an entry being
-- written at the same moment either finishes before the member check or fails
-- afterwards, never half way.
-- ---------------------------------------------------------------------------
create function public.purge_family(fid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform 1 from public.families f where f.id = fid for update;
  if not found then
    return;
  end if;

  if exists (select 1 from public.family_members m where m.family_id = fid) then
    raise exception 'family_has_members: refusing to erase a family somebody still belongs to'
      using errcode = 'restrict_violation';
  end if;

  perform set_config('fairtrail.purge_family', fid::text, true);

  delete from public.notification_outbox where family_id = fid;
  delete from public.events where family_id = fid;
  delete from public.recurring_templates where family_id = fid;
  delete from public.children where family_id = fid;
  delete from public.invites where family_id = fid;
  delete from public.family_entitlements where family_id = fid;
  update public.record_certificates set family_id = null, issued_by = null where family_id = fid;
  delete from public.families where id = fid;

  perform set_config('fairtrail.purge_family', '', true);
end $$;

-- ---------------------------------------------------------------------------
-- 6. erase_account_data: one transaction. Removes the user's memberships, then
-- erases every family that is left with no members and leaves every other
-- family completely untouched. Returns {"erased": [family ids], "kept": [...]}.
--
-- cleared_families is the list prepare_account_deletion returned, after the
-- caller removed those families' receipt files. A family that would be erased
-- but is not in the list (the other parent left in the meantime) makes the call
-- fail and roll back, so files are never left behind without their rows:
-- the caller starts again from prepare_account_deletion.
-- A user with no memberships gets empty lists, so a repeated call is harmless.
-- ---------------------------------------------------------------------------
create function public.erase_account_data(uid uuid, cleared_families uuid[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  fams uuid[];
  fid uuid;
  erased uuid[] := '{}';
  kept uuid[] := '{}';
begin
  if uid is null then
    raise exception 'uid is required';
  end if;

  with gone as (
    delete from public.family_members where user_id = uid returning family_id
  )
  select coalesce(array_agg(family_id order by family_id), '{}') into fams from gone;

  foreach fid in array fams loop
    -- Same lock purge_family takes. If both parents delete their accounts at
    -- the same moment, the second one waits here and then sees that the first
    -- has left, so the family is erased instead of being stranded.
    perform 1 from public.families f where f.id = fid for update;

    if exists (select 1 from public.family_members m where m.family_id = fid) then
      kept := kept || fid;
    elsif fid = any (coalesce(cleared_families, '{}')) then
      perform public.purge_family(fid);
      erased := erased || fid;
    else
      raise exception 'family_not_prepared: receipt files of family % were not removed first', fid;
    end if;
  end loop;

  return jsonb_build_object('erased', to_jsonb(erased), 'kept', to_jsonb(kept));
end $$;

-- Service role only: never callable from the app.
revoke all on function public.prepare_account_deletion(uuid) from public, anon, authenticated;
revoke all on function public.purge_family(uuid) from public, anon, authenticated;
revoke all on function public.erase_account_data(uuid, uuid[]) from public, anon, authenticated;
grant execute on function public.prepare_account_deletion(uuid) to service_role;
grant execute on function public.purge_family(uuid) to service_role;
grant execute on function public.erase_account_data(uuid, uuid[]) to service_role;
