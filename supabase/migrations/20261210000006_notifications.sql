-- Push notifications about ledger activity.
--
-- Delivery is a Supabase Edge Function that sends through FCM (transport only;
-- no ledger data lives in Firebase). This migration holds the data side:
--   * device_tokens: FCM tokens, each owned by one user
--   * notification_outbox: one row per notification to send, created by a
--     trigger on `events`. Clients cannot read or write it.
-- Nothing here updates or deletes `events`.

create table public.device_tokens (
  token text primary key check (length(token) > 0),
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null default 'android' check (platform in ('android')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index device_tokens_user_idx on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;

-- A user manages only their own tokens.
create policy device_tokens_select on public.device_tokens for select to authenticated
  using (user_id = auth.uid());
create policy device_tokens_insert on public.device_tokens for insert to authenticated
  with check (user_id = auth.uid());
create policy device_tokens_update on public.device_tokens for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy device_tokens_delete on public.device_tokens for delete to authenticated
  using (user_id = auth.uid());

revoke all on public.device_tokens from anon;
grant select, insert, update, delete on public.device_tokens to authenticated;

-- A phone token belongs to whoever is signed in on it now. If another account
-- used the same phone earlier, this moves the token (plain RLS cannot, because
-- the old row is not yours).
create function public.register_device_token(device_token text, device_platform text default 'android')
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  insert into public.device_tokens (token, user_id, platform)
  values (device_token, auth.uid(), device_platform)
  on conflict (token) do update
    set user_id = auth.uid(), platform = excluded.platform, updated_at = now();
end $$;

revoke all on function public.register_device_token(text, text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;

-- Outbox. Rows carry only what the message text needs: no amounts, no text.
create table public.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references auth.users (id) on delete cascade,
  family_id uuid not null references public.families (id),
  event_id uuid not null references public.events (id),
  expense_id uuid not null references public.events (id),
  kind text not null check (kind in ('expense_created', 'approved', 'disputed', 'marked_paid')),
  has_reason boolean not null default false,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (event_id, recipient_id)
);
-- RLS on with no policies and no grants: only the service role (the Edge
-- Function) and the trigger below can touch it.
alter table public.notification_outbox enable row level security;
revoke all on public.notification_outbox from anon, authenticated;

create function public.events_after_insert_notify() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  recipient uuid;
  reason_given boolean;
begin
  if new.type not in ('expense_created', 'approved', 'disputed', 'marked_paid') then
    return null;
  end if;

  -- Notifications must never block or undo a ledger write.
  begin
    select user_id into recipient
    from public.family_members
    where family_id = new.family_id and user_id <> new.actor_id
    limit 1;

    if recipient is not null
       and exists (select 1 from public.device_tokens where user_id = recipient) then
      reason_given := new.type = 'disputed'
        and coalesce(length(trim(new.payload::jsonb ->> 'reason')) > 0, false);
      insert into public.notification_outbox
        (recipient_id, family_id, event_id, expense_id, kind, has_reason)
      values
        (recipient, new.family_id, new.id, coalesce(new.ref_event_id, new.id), new.type, reason_given);
    end if;
  exception when others then
    raise warning 'notification outbox insert failed: %', sqlerrm;
  end;
  return null;
end $$;

create trigger events_after_insert_notify
  after insert on public.events
  for each row execute function public.events_after_insert_notify();
