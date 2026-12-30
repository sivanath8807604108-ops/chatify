begin;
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
commit;
