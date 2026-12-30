-- Nexora AI CRM: organisation and team foundation
-- Run once in Supabase SQL Editor. This migration preserves existing leads and activities.

create extension if not exists pgcrypto;

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 2 and 120),
  owner_id uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table if not exists public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member','viewer')),
  joined_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

alter table public.leads add column if not exists organization_id uuid references public.organizations(id) on delete cascade;
alter table public.lead_activities add column if not exists organization_id uuid references public.organizations(id) on delete cascade;

-- Give each existing account its own organisation first, preserving current data isolation.
do $$
declare u record; org_id uuid;
begin
  for u in
    select distinct user_id from public.leads
    union
    select distinct user_id from public.lead_activities
    union
    select id as user_id from auth.users
  loop
    select id into org_id from public.organizations where owner_id = u.user_id order by created_at limit 1;
    if org_id is null then
      insert into public.organizations(name, owner_id)
      values ('My workspace', u.user_id) returning id into org_id;
      insert into public.organization_members(organization_id, user_id, role)
      values (org_id, u.user_id, 'owner') on conflict do nothing;
    else
      insert into public.organization_members(organization_id, user_id, role)
      values (org_id, u.user_id, 'owner') on conflict do nothing;
    end if;
    update public.leads set organization_id = org_id
      where user_id = u.user_id and organization_id is null;
    update public.lead_activities set organization_id = org_id
      where user_id = u.user_id and organization_id is null;
  end loop;
end $$;

create index if not exists org_members_user_idx on public.organization_members(user_id, organization_id);
create index if not exists leads_org_updated_idx on public.leads(organization_id, updated_at desc);
create index if not exists activities_org_created_idx on public.lead_activities(organization_id, created_at desc);

create or replace function public.nexora_is_org_member(target_org uuid)
returns boolean language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.organization_members m
    where m.organization_id = target_org and m.user_id = auth.uid()
  );
$$;

create or replace function public.nexora_org_role(target_org uuid)
returns text language sql stable security definer
set search_path = public
as $$
  select m.role from public.organization_members m
  where m.organization_id = target_org and m.user_id = auth.uid()
  limit 1;
$$;

create or replace function public.nexora_create_organization(org_name text)
returns uuid language plpgsql security definer
set search_path = public
as $$
declare new_org uuid;
begin
  if auth.uid() is null then raise exception 'Sign in is required'; end if;
  if char_length(trim(coalesce(org_name,''))) < 2 or char_length(trim(org_name)) > 120 then
    raise exception 'Organisation name must be between 2 and 120 characters';
  end if;
  insert into public.organizations(name, owner_id)
  values (trim(org_name), auth.uid()) returning id into new_org;
  insert into public.organization_members(organization_id, user_id, role)
  values (new_org, auth.uid(), 'owner');
  return new_org;
end;
$$;

revoke all on function public.nexora_is_org_member(uuid) from public;
revoke all on function public.nexora_org_role(uuid) from public;
revoke all on function public.nexora_create_organization(text) from public;
grant execute on function public.nexora_is_org_member(uuid) to authenticated;
grant execute on function public.nexora_org_role(uuid) to authenticated;
grant execute on function public.nexora_create_organization(text) to authenticated;

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;

drop policy if exists "Read own leads" on public.leads;
drop policy if exists "Insert own leads" on public.leads;
drop policy if exists "Update own leads" on public.leads;
drop policy if exists "Delete own leads" on public.leads;
create policy "Members read organisation leads" on public.leads
for select to authenticated using (public.nexora_is_org_member(organization_id));
create policy "Editors add organisation leads" on public.leads
for insert to authenticated with check (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin','member')
  and user_id = auth.uid()
);
create policy "Editors update organisation leads" on public.leads
for update to authenticated using (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin','member')
) with check (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin','member')
);
create policy "Owners admins delete organisation leads" on public.leads
for delete to authenticated using (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin')
);

drop policy if exists "Read own activities" on public.lead_activities;
drop policy if exists "Insert own activities" on public.lead_activities;
drop policy if exists "Delete own activities" on public.lead_activities;
create policy "Members read organisation activities" on public.lead_activities
for select to authenticated using (public.nexora_is_org_member(organization_id));
create policy "Editors add organisation activities" on public.lead_activities
for insert to authenticated with check (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin','member')
  and user_id = auth.uid()
  and exists (
    select 1 from public.leads l
    where l.id = lead_activities.lead_id and l.organization_id = lead_activities.organization_id
  )
);
create policy "Owners admins delete organisation activities" on public.lead_activities
for delete to authenticated using (
  public.nexora_is_org_member(organization_id)
  and public.nexora_org_role(organization_id) in ('owner','admin')
);

drop policy if exists "Members read their organisations" on public.organizations;
create policy "Members read their organisations" on public.organizations
for select to authenticated using (public.nexora_is_org_member(id));
drop policy if exists "Owners update their organisations" on public.organizations;
create policy "Owners update their organisations" on public.organizations
for update to authenticated using (
  public.nexora_is_org_member(id) and public.nexora_org_role(id) = 'owner'
) with check (
  public.nexora_is_org_member(id) and public.nexora_org_role(id) = 'owner'
);

drop policy if exists "Members read team roster" on public.organization_members;
create policy "Members read team roster" on public.organization_members
for select to authenticated using (public.nexora_is_org_member(organization_id));

-- Membership changes are intentionally not open to browser-side inserts.
-- A verified invitation workflow must be added before members can be invited.
