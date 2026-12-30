-- Display names are visible only to the account owner and their project groupmates.
begin;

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
create policy profiles_read on public.profiles
  for select to authenticated
  using (
    id = auth.uid()
    or exists (
      select 1
      from public.group_members other_member
      where other_member.user_id = profiles.id
        and public.is_group_member(other_member.group_id)
    )
  );

drop policy if exists profiles_create_self on public.profiles;
create policy profiles_create_self on public.profiles
  for insert to authenticated
  with check (id = auth.uid());

drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

create or replace function public.create_profile_for_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id, display_name)
  values (new.id, nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''))
  on conflict (id) do nothing;
  return new;
end
$$;

drop trigger if exists create_profile_after_signup on auth.users;
create trigger create_profile_after_signup
  after insert on auth.users
  for each row execute function public.create_profile_for_new_user();

insert into public.profiles(id, display_name)
select u.id, nullif(trim(u.raw_user_meta_data ->> 'display_name'), '')
from auth.users u
on conflict (id) do update
set display_name = coalesce(public.profiles.display_name, excluded.display_name);

commit;
