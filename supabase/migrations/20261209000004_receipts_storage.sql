-- Receipt photos. Path convention: <family_id>/<uuid>.<ext>
-- Members of that family can upload and read. Nobody can overwrite or delete:
-- there is no UPDATE or DELETE policy on this bucket.

insert into storage.buckets (id, name, public)
values ('receipts', 'receipts', false)
on conflict (id) do nothing;

create policy receipts_select on storage.objects for select to authenticated
  using (
    bucket_id = 'receipts'
    and public.is_family_member(((storage.foldername(name))[1])::uuid)
  );

create policy receipts_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'receipts'
    and public.is_family_member(((storage.foldername(name))[1])::uuid)
  );
