# Supabase setup for the restaurant admin

The Flutter client uses Supabase Auth and Postgres with row-level security. The app uses only a project URL and a **publishable** key. Never put a `service_role` or secret key in Flutter, a `--dart-define`, or a checked-in file.

## Set up the project

1. Create a Supabase project owned by the restaurant owner. Keep its recovery email and billing access under the owner's control.
2. In **Authentication → Sign In / Providers**, turn on **Allow anonymous sign-ins**. Customers are signed in this way so their orders, reservations and points stay linked to their phone.
3. In Supabase **SQL Editor**, run these files in order:
   1. [`migrations/20261007000000_admin_foundation.sql`](migrations/20261007000000_admin_foundation.sql)
   2. [`migrations/20261214000000_customers_orders_reservations.sql`](migrations/20261214000000_customers_orders_reservations.sql)
4. In **Authentication → Users**, create the owner's user account. Use the password reset flow if the owner forgets the password; do not store passwords in this app.
5. In SQL Editor, replace the email below with the owner's login email and grant the first admin role:

   ```sql
   insert into public.user_roles (user_id, role)
   select id, 'admin' from auth.users where email = 'OWNER_EMAIL'
   on conflict (user_id) do update set role = excluded.role;
   ```

6. Copy the project URL and publishable key from **Project Settings → API Keys**. Run the app with:

   ```powershell
   flutter run -d chrome --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

   Replace `chrome` with an Android device id to run on a phone/emulator. The key is intended for client apps; database policies enforce what it can access.

## Staff roles

Create staff users in Supabase Auth, then assign a role from SQL Editor. A staff role can be limited to a branch:

```sql
insert into public.user_roles (user_id, role, branch_id)
select id, 'staff', 'al_nuqra' from auth.users where email = 'STAFF_EMAIL'
on conflict (user_id) do update
set role = excluded.role, branch_id = excluded.branch_id;
```

Admins can edit menu items, options, and branches. Staff can view orders for their assigned branch and change order statuses. Role records cannot be written through the app. Use a strong unique password and Supabase's recovery process for account recovery.

## Current limits

- The database schema and protected admin UI are ready to configure, but they are not connected until the project values and migration are applied.
- This migration seeds the categories, two branch records, and the app's current 36 demo menu items. Verify prices, translations, photos, allergens, and option prices with the restaurant owner before treating the data as authoritative.
- Once Supabase is configured, customer browsing, item options, and branch/contact details load from the same active catalog that the admin edits. Without a project configuration, the app keeps using bundled demo data.
- Customer checkout still creates a local demo order. This schema intentionally has no public order-insert policy, so the demo cannot create real orders or accept payments. A secure order-submission flow and payment-provider integration need to be added before launch.
- Orders and customer contact details are visible only to provisioned staff for their branch and admins. Keep staff accounts restricted to the people who handle orders.
