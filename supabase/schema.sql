-- Run in Supabase SQL Editor. Auth is provided by Supabase Auth.
create extension if not exists pgcrypto;
create table if not exists public.groups(id uuid primary key default gen_random_uuid(),name text not null,invite_code text not null unique default encode(gen_random_bytes(6),'hex'),created_by uuid not null references auth.users(id) on delete cascade,created_at timestamptz not null default now());
create table if not exists public.group_members(group_id uuid not null references public.groups(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,joined_at timestamptz not null default now(),primary key(group_id,user_id));
create table if not exists public.messages(id uuid primary key default gen_random_uuid(),group_id uuid not null references public.groups(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,body text not null,created_at timestamptz not null default now());
create table if not exists public.tasks(id uuid primary key default gen_random_uuid(),group_id uuid not null references public.groups(id) on delete cascade,message_id uuid references public.messages(id) on delete set null,title text not null,owner_id uuid references auth.users(id) on delete set null,due_at date,is_done boolean not null default false,created_by uuid not null references auth.users(id) on delete cascade,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.decisions(id uuid primary key default gen_random_uuid(),group_id uuid not null references public.groups(id) on delete cascade,message_id uuid references public.messages(id) on delete set null,title text not null,created_by uuid not null references auth.users(id) on delete cascade,created_at timestamptz not null default now());
create table if not exists public.project_files(id uuid primary key default gen_random_uuid(),group_id uuid not null references public.groups(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,name text not null,storage_path text not null,size_bytes bigint not null default 0,created_at timestamptz not null default now());
create or replace function public.is_group_member(target uuid) returns boolean language sql security definer set search_path=public as $$ select exists(select 1 from public.group_members where group_id=target and user_id=auth.uid()) $$;
create or replace function public.join_group_by_code(code text) returns uuid language plpgsql security definer set search_path=public as $$ declare target uuid; begin if auth.uid() is null then raise exception 'Sign in first'; end if; select id into target from public.groups where invite_code=code; if target is null then return null; end if; insert into public.group_members(group_id,user_id) values(target,auth.uid()) on conflict do nothing; return target; end $$;
grant execute on function public.join_group_by_code(text) to authenticated;
alter table public.groups enable row level security; alter table public.group_members enable row level security; alter table public.messages enable row level security; alter table public.tasks enable row level security; alter table public.decisions enable row level security; alter table public.project_files enable row level security;
drop policy if exists group_read on public.groups; create policy group_read on public.groups for select using(public.is_group_member(id) or created_by=auth.uid());
drop policy if exists group_create on public.groups; create policy group_create on public.groups for insert with check(created_by=auth.uid());
drop policy if exists membership_read on public.group_members; create policy membership_read on public.group_members for select using(public.is_group_member(group_id) or user_id=auth.uid());
drop policy if exists membership_join on public.group_members; create policy membership_join on public.group_members for insert with check(user_id=auth.uid());
drop policy if exists messages_read on public.messages; create policy messages_read on public.messages for select using(public.is_group_member(group_id));
drop policy if exists messages_create on public.messages; create policy messages_create on public.messages for insert with check(public.is_group_member(group_id) and user_id=auth.uid());
drop policy if exists messages_edit on public.messages; create policy messages_edit on public.messages for update using(user_id=auth.uid());
drop policy if exists tasks_read on public.tasks; create policy tasks_read on public.tasks for select using(public.is_group_member(group_id));
drop policy if exists tasks_create on public.tasks; create policy tasks_create on public.tasks for insert with check(public.is_group_member(group_id) and created_by=auth.uid());
drop policy if exists tasks_edit on public.tasks; create policy tasks_edit on public.tasks for update using(public.is_group_member(group_id));
drop policy if exists decisions_read on public.decisions; create policy decisions_read on public.decisions for select using(public.is_group_member(group_id));
drop policy if exists decisions_create on public.decisions; create policy decisions_create on public.decisions for insert with check(public.is_group_member(group_id) and created_by=auth.uid());
drop policy if exists files_read on public.project_files; create policy files_read on public.project_files for select using(public.is_group_member(group_id));
drop policy if exists files_create on public.project_files; create policy files_create on public.project_files for insert with check(public.is_group_member(group_id) and user_id=auth.uid());
insert into storage.buckets(id,name,public) values('project-files','project-files',false) on conflict(id) do nothing;
drop policy if exists project_upload on storage.objects; create policy project_upload on storage.objects for insert to authenticated with check(bucket_id='project-files' and public.is_group_member(((storage.foldername(name))[1])::uuid));
drop policy if exists project_download on storage.objects; create policy project_download on storage.objects for select to authenticated using(bucket_id='project-files' and public.is_group_member(((storage.foldername(name))[1])::uuid));
do $$ begin alter publication supabase_realtime add table public.messages; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.tasks; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.decisions; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.project_files; exception when duplicate_object then null; end $$;


-- Private one-to-one text conversations. Phone contact details are never stored here.
create table if not exists public.private_conversations (
  id uuid primary key default gen_random_uuid(),
  user_low uuid not null references auth.users(id) on delete cascade,
  user_high uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint private_conversations_distinct_users check (user_low < user_high),
  constraint private_conversations_unique_pair unique (user_low, user_high)
);

create table if not exists public.private_conversation_members (
  conversation_id uuid not null references public.private_conversations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create table if not exists public.private_chat_lookup_limits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_started_at timestamptz not null default now(),
  lookup_count integer not null default 0 check (lookup_count >= 0)
);
revoke all on public.private_chat_lookup_limits from public, anon, authenticated;
create table if not exists public.private_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.private_conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index if not exists private_messages_conversation_created_idx
  on public.private_messages (conversation_id, created_at);

create or replace function public.is_private_conversation_member(target uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.private_conversation_members m
    where m.conversation_id = target and m.user_id = auth.uid()
  )
$$;
revoke all on function public.is_private_conversation_member(uuid) from public, anon;
grant execute on function public.is_private_conversation_member(uuid) to authenticated;

-- Looks up only the exact email or phone the signed-in user selected locally.
-- It returns no profile data and creates/reuses only that two-person conversation.
create or replace function public.start_private_conversation(contact_email text default null, contact_phone text default null)
returns uuid language plpgsql security definer set search_path = public, auth
as $$
declare
  caller uuid := auth.uid();
  target uuid;
  conversation uuid;
  lower_id uuid;
  higher_id uuid;
  attempts integer;
begin
  if caller is null then raise exception 'Sign in first'; end if;

  insert into public.private_chat_lookup_limits(user_id, window_started_at, lookup_count)
    values (caller, now(), 1)
    on conflict (user_id) do update set
      lookup_count = case when now() >= private_chat_lookup_limits.window_started_at + interval '1 hour'
                          then 1 else private_chat_lookup_limits.lookup_count + 1 end,
      window_started_at = case when now() >= private_chat_lookup_limits.window_started_at + interval '1 hour'
                               then now() else private_chat_lookup_limits.window_started_at end
    returning lookup_count into attempts;
  if attempts > 30 then raise exception 'Too many contact matches. Try again later.'; end if;

  if nullif(trim(contact_email), '') is not null then
    select u.id into target from auth.users u
      where lower(u.email) = lower(trim(contact_email))
        and (u.email_confirmed_at is not null or u.phone_confirmed_at is not null) limit 1;
  end if;
  if target is null and nullif(trim(contact_phone), '') is not null then
    select u.id into target from auth.users u
      where regexp_replace(coalesce(u.phone, ''), '\D', '', 'g') =
            regexp_replace(contact_phone, '\D', '', 'g')
        and regexp_replace(contact_phone, '\D', '', 'g') <> ''
        and (u.email_confirmed_at is not null or u.phone_confirmed_at is not null)
      limit 1;
  end if;
  if target is null or target = caller then return null; end if;

  lower_id := least(caller, target);
  higher_id := greatest(caller, target);
  insert into public.private_conversations(user_low, user_high)
    values (lower_id, higher_id)
    on conflict (user_low, user_high) do update set user_low = excluded.user_low
    returning id into conversation;
  insert into public.private_conversation_members(conversation_id, user_id)
    values (conversation, caller), (conversation, target) on conflict do nothing;
  return conversation;
end
$$;
revoke all on function public.start_private_conversation(text, text) from public, anon;
grant execute on function public.start_private_conversation(text, text) to authenticated;

alter table public.private_conversations enable row level security;
alter table public.private_conversation_members enable row level security;
alter table public.private_messages enable row level security;

drop policy if exists private_conversations_read on public.private_conversations;
create policy private_conversations_read on public.private_conversations
  for select to authenticated using (public.is_private_conversation_member(id));
drop policy if exists private_members_read on public.private_conversation_members;
create policy private_members_read on public.private_conversation_members
  for select to authenticated using (public.is_private_conversation_member(conversation_id));
drop policy if exists private_messages_read on public.private_messages;
create policy private_messages_read on public.private_messages
  for select to authenticated using (public.is_private_conversation_member(conversation_id));
drop policy if exists private_messages_create on public.private_messages;
create policy private_messages_create on public.private_messages
  for insert to authenticated with check (
    sender_id = auth.uid() and public.is_private_conversation_member(conversation_id)
  );

revoke all on public.private_conversations, public.private_conversation_members, public.private_messages from anon;
grant select on public.private_conversations, public.private_conversation_members to authenticated;
grant select, insert on public.private_messages to authenticated;

do $$ begin
  alter publication supabase_realtime add table public.private_messages;
  alter publication supabase_realtime add table public.private_conversation_members;
exception when duplicate_object then null;
end $$;


-- Existing-database launch hardening is also kept in supabase/migrations/20261226_launch_security.sql.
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

-- Group scoped display profiles. Keep in sync with 20261227_profiles.sql.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  updated_at timestamptz not null default now(),
  constraint profiles_display_name_length check (
    display_name is null or char_length(trim(display_name)) between 1 and 40
  )
);
alter table public.profiles enable row level security;
revoke all on public.profiles from public, anon;
grant select, insert, update on public.profiles to authenticated;
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (
  id = auth.uid() or exists (
    select 1 from public.group_members other_member
    where other_member.user_id = profiles.id and public.is_group_member(other_member.group_id)
  )
);
drop policy if exists profiles_create_self on public.profiles;
create policy profiles_create_self on public.profiles for insert to authenticated with check (id = auth.uid());
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create or replace function public.create_profile_for_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$ begin
  insert into public.profiles(id, display_name)
  values (new.id, nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists create_profile_after_signup on auth.users;
create trigger create_profile_after_signup after insert on auth.users
for each row execute function public.create_profile_for_new_user();
insert into public.profiles(id, display_name)
select u.id, nullif(trim(u.raw_user_meta_data ->> 'display_name'), '') from auth.users u
on conflict (id) do update set display_name = coalesce(public.profiles.display_name, excluded.display_name);


-- Public profile avatars; members control writes to their own storage folder.
alter table public.profiles add column if not exists avatar_path text;
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types) values ('avatars','avatars',true,2097152,array['image/jpeg','image/png','image/webp']) on conflict (id) do update set public=true,file_size_limit=2097152,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists avatars_public_read on storage.objects; create policy avatars_public_read on storage.objects for select to public using(bucket_id='avatars');
drop policy if exists avatars_insert_own_folder on storage.objects; create policy avatars_insert_own_folder on storage.objects for insert to authenticated with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists avatars_update_own_folder on storage.objects; create policy avatars_update_own_folder on storage.objects for update to authenticated using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists avatars_delete_own_folder on storage.objects; create policy avatars_delete_own_folder on storage.objects for delete to authenticated using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists profiles_private_chat_read on public.profiles; create policy profiles_private_chat_read on public.profiles for select to authenticated using (exists (select 1 from public.private_conversation_members mine join public.private_conversation_members theirs on theirs.conversation_id=mine.conversation_id where mine.user_id=auth.uid() and theirs.user_id=profiles.id));


create table if not exists public.milestones (id uuid primary key default gen_random_uuid(),task_id uuid not null references public.tasks(id) on delete cascade,title text not null check(char_length(trim(title)) between 1 and 120),position integer not null default 0,completed_at timestamptz);
create index if not exists milestones_task_position_idx on public.milestones(task_id,position);
alter table public.milestones enable row level security; revoke all on public.milestones from public,anon; grant select,insert,update,delete on public.milestones to authenticated;
drop policy if exists milestones_read on public.milestones; create policy milestones_read on public.milestones for select to authenticated using(exists(select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_create on public.milestones; create policy milestones_create on public.milestones for insert to authenticated with check(exists(select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_edit on public.milestones; create policy milestones_edit on public.milestones for update to authenticated using(exists(select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id))) with check(exists(select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_delete on public.milestones; create policy milestones_delete on public.milestones for delete to authenticated using(exists(select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));


create table if not exists public.message_reactions(id uuid primary key default gen_random_uuid(),group_id uuid not null references public.groups(id) on delete cascade,message_id uuid not null references public.messages(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,emoji text not null check(emoji in ('👍','❤️','😂','🎉')),created_at timestamptz not null default now(),unique(message_id,user_id,emoji));
create index if not exists message_reactions_group_idx on public.message_reactions(group_id,message_id);
alter table public.message_reactions enable row level security; revoke all on public.message_reactions from public,anon; grant select,insert,delete on public.message_reactions to authenticated;
drop policy if exists message_reactions_read on public.message_reactions; create policy message_reactions_read on public.message_reactions for select to authenticated using(public.is_group_member(group_id));
drop policy if exists message_reactions_add on public.message_reactions; create policy message_reactions_add on public.message_reactions for insert to authenticated with check(user_id=auth.uid() and public.is_group_member(group_id) and exists(select 1 from public.messages m where m.id=message_reactions.message_id and m.group_id=message_reactions.group_id));
drop policy if exists message_reactions_remove on public.message_reactions; create policy message_reactions_remove on public.message_reactions for delete to authenticated using(user_id=auth.uid() and public.is_group_member(group_id));

create table if not exists public.milestone_streak_days (
  user_id uuid not null references auth.users(id) on delete cascade,
  activity_date date not null,
  created_at timestamptz not null default now(),
  primary key (user_id, activity_date)
);
alter table public.milestone_streak_days enable row level security;
revoke all on public.milestone_streak_days from public, anon;
grant select, insert on public.milestone_streak_days to authenticated;
drop policy if exists milestone_streak_days_read_own on public.milestone_streak_days;
create policy milestone_streak_days_read_own on public.milestone_streak_days for select to authenticated using (user_id = auth.uid());
drop policy if exists milestone_streak_days_insert_own on public.milestone_streak_days;
create policy milestone_streak_days_insert_own on public.milestone_streak_days for insert to authenticated with check (user_id = auth.uid());
