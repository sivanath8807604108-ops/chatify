begin;
create table if not exists public.message_reactions (
 id uuid primary key default gen_random_uuid(),
 group_id uuid not null references public.groups(id) on delete cascade,
 message_id uuid not null references public.messages(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 emoji text not null check (emoji in ('👍','❤️','😂','🎉')),
 created_at timestamptz not null default now(),
 unique(message_id,user_id,emoji)
);
create index if not exists message_reactions_group_idx on public.message_reactions(group_id,message_id);
alter table public.message_reactions enable row level security;
revoke all on public.message_reactions from public,anon;
grant select,insert,delete on public.message_reactions to authenticated;
drop policy if exists message_reactions_read on public.message_reactions;
create policy message_reactions_read on public.message_reactions for select to authenticated using(public.is_group_member(group_id));
drop policy if exists message_reactions_add on public.message_reactions;
create policy message_reactions_add on public.message_reactions for insert to authenticated with check(user_id=auth.uid() and public.is_group_member(group_id) and exists(select 1 from public.messages m where m.id=message_reactions.message_id and m.group_id=message_reactions.group_id));
drop policy if exists message_reactions_remove on public.message_reactions;
create policy message_reactions_remove on public.message_reactions for delete to authenticated using(user_id=auth.uid() and public.is_group_member(group_id));
do $$ begin alter publication supabase_realtime add table public.message_reactions; exception when duplicate_object then null; end $$;
commit;
