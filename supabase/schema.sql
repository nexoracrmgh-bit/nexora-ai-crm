-- Nexora AI CRM database schema (run in Supabase SQL Editor)
create extension if not exists pgcrypto;
create table if not exists public.leads (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 name text not null,
 company text,
 email text,
 phone text,
 source text not null default 'Other',
 status text not null default 'New' check (status in ('New','Contacted','Qualified','Proposal','Won','Lost')),
 deal_value numeric(12,2) not null default 0 check (deal_value >= 0),
 currency text not null default 'GHS',
 next_follow_up date,
 notes text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.lead_activities (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 lead_id uuid not null references public.leads(id) on delete cascade,
 activity_type text not null default 'Note' check (activity_type in ('Note','Call','Email','WhatsApp','Meeting')),
 body text not null,
 created_at timestamptz not null default now()
);
create index if not exists leads_user_updated_idx on public.leads(user_id,updated_at desc);
create index if not exists leads_user_followup_idx on public.leads(user_id,next_follow_up);
create index if not exists activities_lead_created_idx on public.lead_activities(lead_id,created_at desc);
create or replace function public.nexora_set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at=now(); return new; end; $$;
drop trigger if exists leads_updated_at on public.leads;
create trigger leads_updated_at before update on public.leads for each row execute function public.nexora_set_updated_at();
alter table public.leads enable row level security;
alter table public.lead_activities enable row level security;
drop policy if exists "Read own leads" on public.leads;
create policy "Read own leads" on public.leads for select to authenticated using (auth.uid()=user_id);
drop policy if exists "Insert own leads" on public.leads;
create policy "Insert own leads" on public.leads for insert to authenticated with check (auth.uid()=user_id);
drop policy if exists "Update own leads" on public.leads;
create policy "Update own leads" on public.leads for update to authenticated using (auth.uid()=user_id) with check (auth.uid()=user_id);
drop policy if exists "Delete own leads" on public.leads;
create policy "Delete own leads" on public.leads for delete to authenticated using (auth.uid()=user_id);
drop policy if exists "Read own activities" on public.lead_activities;
create policy "Read own activities" on public.lead_activities for select to authenticated using (auth.uid()=user_id);
drop policy if exists "Insert own activities" on public.lead_activities;
create policy "Insert own activities" on public.lead_activities for insert to authenticated with check (
 auth.uid()=user_id and exists(select 1 from public.leads l where l.id=lead_id and l.user_id=auth.uid())
);
drop policy if exists "Delete own activities" on public.lead_activities;
create policy "Delete own activities" on public.lead_activities for delete to authenticated using (auth.uid()=user_id);
