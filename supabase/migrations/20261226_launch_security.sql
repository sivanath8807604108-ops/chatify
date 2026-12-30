-- Safe launch hardening for existing CHATIFY databases.
begin;

-- Group membership can be created directly only by the group creator.
drop policy if exists membership_join on public.group_members;
drop policy if exists membership_create on public.group_members;
create policy membership_create on public.group_members
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.groups g
      where g.id = group_id and g.created_by = auth.uid()
    )
  );

-- Joining by invite is the only self-join path.
create or replace function public.join_group_by_code(code text)
returns uuid language plpgsql security definer set search_path = public
as $$
declare target uuid;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  select id into target from public.groups
    where lower(invite_code) = lower(trim(code));
  if target is null then return null; end if;
  insert into public.group_members(group_id, user_id)
    values (target, auth.uid()) on conflict do nothing;
  return target;
end
$$;
revoke all on function public.join_group_by_code(text) from public, anon;
grant execute on function public.join_group_by_code(text) to authenticated;

-- Creator checks are isolated from group_members RLS to avoid policy recursion.
create or replace function public.is_group_creator(target uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.groups where id = target and created_by = auth.uid()
  )
$$;
revoke all on function public.is_group_creator(uuid) from public, anon;
grant execute on function public.is_group_creator(uuid) to authenticated;

-- A creator can remove a member. The invite code changes in the same transaction.
create or replace function public.remove_group_member(target_group uuid, target_user uuid)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() is null or not public.is_group_creator(target_group) then
    raise exception 'Only the group creator can remove members';
  end if;
  if target_user = auth.uid() then raise exception 'The creator cannot remove themselves'; end if;
  delete from public.group_members
    where group_id = target_group and user_id = target_user;
  if not found then raise exception 'Member not found'; end if;
  update public.groups
    set invite_code = encode(gen_random_bytes(6), 'hex')
    where id = target_group;
end
$$;
revoke all on function public.remove_group_member(uuid, uuid) from public, anon;
grant execute on function public.remove_group_member(uuid, uuid) to authenticated;

create or replace function public.reset_group_invite_code(target_group uuid)
returns text language plpgsql security definer set search_path = public
as $$
declare new_code text;
begin
  if auth.uid() is null or not public.is_group_creator(target_group) then
    raise exception 'Only the group creator can reset the invite code';
  end if;
  new_code := encode(gen_random_bytes(6), 'hex');
  update public.groups set invite_code = new_code where id = target_group;
  return new_code;
end
$$;
revoke all on function public.reset_group_invite_code(uuid) from public, anon;
grant execute on function public.reset_group_invite_code(uuid) to authenticated;

-- Remove message editing through the API.
drop policy if exists messages_edit on public.messages;
revoke update on public.messages from public, anon, authenticated;

-- Keep task updates on the four intended columns only.
drop policy if exists tasks_edit on public.tasks;
revoke update on public.tasks from public, anon, authenticated;
grant update (title, owner_id, due_at, is_done) on public.tasks to authenticated;
create policy tasks_edit on public.tasks
  for update to authenticated
  using (public.is_group_member(group_id))
  with check (public.is_group_member(group_id));

-- Keep all project records group-scoped. Authors may delete their own records,
-- and group creators may delete any record in their group.
drop policy if exists groups_delete on public.groups;
create policy groups_delete on public.groups for delete to authenticated
  using (created_by = auth.uid());
drop policy if exists messages_delete on public.messages;
create policy messages_delete on public.messages for delete to authenticated
  using (user_id = auth.uid() or public.is_group_creator(group_id));
drop policy if exists tasks_delete on public.tasks;
create policy tasks_delete on public.tasks for delete to authenticated
  using (created_by = auth.uid() or public.is_group_creator(group_id));
drop policy if exists decisions_delete on public.decisions;
create policy decisions_delete on public.decisions for delete to authenticated
  using (created_by = auth.uid() or public.is_group_creator(group_id));
drop policy if exists files_delete on public.project_files;
create policy files_delete on public.project_files for delete to authenticated
  using (user_id = auth.uid() or public.is_group_creator(group_id));
revoke delete on public.groups, public.messages, public.tasks, public.decisions, public.project_files from public, anon, authenticated;
grant delete on public.groups, public.messages, public.tasks, public.decisions, public.project_files to authenticated;

-- File metadata must match the first storage path segment.
drop policy if exists files_create on public.project_files;
create policy files_create on public.project_files for insert to authenticated
  with check (
    public.is_group_member(group_id)
    and user_id = auth.uid()
    and storage_path like group_id::text || '/%'
  );

-- Apply text limits to new and changed rows without rejecting old rows.
do $$ begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.messages'::regclass and conname = 'messages_body_max_4000') then
    alter table public.messages add constraint messages_body_max_4000 check (char_length(body) <= 4000) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conrelid = 'public.groups'::regclass and conname = 'groups_name_max_80') then
    alter table public.groups add constraint groups_name_max_80 check (char_length(name) <= 80) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conrelid = 'public.tasks'::regclass and conname = 'tasks_title_max_200') then
    alter table public.tasks add constraint tasks_title_max_200 check (char_length(title) <= 200) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conrelid = 'public.decisions'::regclass and conname = 'decisions_title_max_500') then
    alter table public.decisions add constraint decisions_title_max_500 check (char_length(title) <= 500) not valid;
  end if;
end $$;

-- Limit uploads to 10 MiB and require a group-prefixed object path.
insert into storage.buckets (id, name, public, file_size_limit)
  values ('project-files', 'project-files', false, 10485760)
  on conflict (id) do update set file_size_limit = excluded.file_size_limit;
drop policy if exists project_upload on storage.objects;
create policy project_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'project-files'
    and array_length(storage.foldername(name), 1) >= 1
    and name like ((storage.foldername(name))[1] || '/%')
    and case
      when (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      then public.is_group_member(((storage.foldername(name))[1])::uuid)
      else false
    end
  );
drop policy if exists project_download on storage.objects;
create policy project_download on storage.objects for select to authenticated
  using (
    bucket_id = 'project-files'
    and case
      when (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      then public.is_group_member(((storage.foldername(name))[1])::uuid)
      else false
    end
  );
drop policy if exists project_delete on storage.objects;
create policy project_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'project-files'
    and case
      when (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      then public.is_group_creator(((storage.foldername(name))[1])::uuid)
        or exists (
          select 1 from public.project_files f
          where f.storage_path = storage.objects.name and f.user_id = auth.uid()
        )
      else false
    end
  );
grant delete on storage.objects to authenticated;

commit;
