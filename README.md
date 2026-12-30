# Nexora AI CRM

Responsive lead-management web app for desktop and mobile.

## Current features
- Supabase email sign-up and sign-in
- Per-account private lead records protected by PostgreSQL Row Level Security
- Add and edit leads, company details, contact details, source, status, deal value and follow-up date
- Search and status filters
- Overview metrics and upcoming follow-ups
- Activity log entries (notes, calls, email, WhatsApp and meetings)
- CSV export

## Setup
This repository contains the web app, but cloud login and saved data need a Supabase project.

1. Create a Supabase project at https://supabase.com/ . Start with the free tier; ask a parent/guardian to help with account ownership and any billing settings.
2. In Supabase, open **SQL Editor**, create a query, paste the full contents of `supabase/schema.sql`, and run it.
3. In **Project Settings → API**, copy the Project URL and the **publishable** key (or legacy anon/public key).
4. Deploy this repository using GitHub Pages (Settings → Pages → Deploy from a branch → main → /root).
5. Open the published site, enter the Project URL and public key in the connection panel, then select **Save connection**.
6. Create an account. If email confirmation is enabled, confirm your email before signing in.

## Security
- The browser must contain only the Supabase publishable/anon key.
- Never place a Supabase service_role key, secret key, password, or private token in this repository.
- Row Level Security is enabled for both tables. Each signed-in account can access only its own records.
- Before using with real customers, test account separation and review the setup with a trusted adult/developer.

## Current limitations
This is a working first CRM foundation, not yet the complete commercial product. AI reply generation, official WhatsApp Business Platform integration, automatic scheduled notifications, team roles, billing, audit logs and production security review are not included yet. No paid service has been connected or activated by this code.
