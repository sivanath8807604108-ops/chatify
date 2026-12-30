begin;
create table if not exists public.milestones (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 120),
  position integer not null default 0,
  completed_at timestamptz
);
create index if not exists milestones_task_position_idx on public.milestones(task_id, position);
alter table public.milestones enable row level security;
revoke all on public.milestones from public, anon;
grant select, insert, update, delete on public.milestones to authenticated;
drop policy if exists milestones_read on public.milestones;
create policy milestones_read on public.milestones for select to authenticated
using (exists (select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_create on public.milestones;
create policy milestones_create on public.milestones for insert to authenticated
with check (exists (select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_edit on public.milestones;
create policy milestones_edit on public.milestones for update to authenticated
using (exists (select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)))
with check (exists (select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
drop policy if exists milestones_delete on public.milestones;
create policy milestones_delete on public.milestones for delete to authenticated
using (exists (select 1 from public.tasks t where t.id=milestones.task_id and public.is_group_member(t.group_id)));
do $$ begin alter publication supabase_realtime add table public.milestones;
exception when duplicate_object then null; end $$;
commit;
