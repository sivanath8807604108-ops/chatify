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
