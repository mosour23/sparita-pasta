# Connecting the app to Supabase

This guide connects the Sparita Pasta app to a real Supabase project, so that
orders, reservations and the meal card are saved and reach the restaurant.
It takes about 30 minutes, and nothing in it requires writing code.

Without Supabase the app runs in **demo mode**: a sample menu, orders and
reservations kept on the phone, and a sample meal card with 5 stamps. Demo mode keeps working
after you finish this guide whenever the app is started without the two
Supabase values from Part 6.

Supabase sometimes renames buttons and menus. If a name below doesn't match
exactly, look for the closest one.

## What you will need

- A Supabase account owned by the restaurant (not by a developer). Keep the
  account's email, password reset and billing under the owner's control.
- The email address the owner will use to log in to the app's admin area.
- The email addresses of any staff who should see orders.
- A computer with Flutter installed, to run or build the app.

## Keep these values safe

Supabase shows several keys. The app needs only two values:

| Value | Where to find it | Safe to put in the app? |
|---|---|---|
| **Project URL**, such as `https://abcd1234.supabase.co` | Project Settings → API Keys (or Data API) | Yes |
| **Publishable key**, starting with `sb_publishable_` | Project Settings → API Keys | Yes. It is made for apps; the database rules decide what it can do. |
| **Secret key** or **`service_role` key** | Project Settings → API Keys | **Never.** Don't put it in the app or a build command, don't commit it to GitHub, and don't paste it into chats. |

Never commit either value to GitHub. They are passed in when the app is run
or built (Part 6).

---

## Part 1: Create the project

1. Sign in at supabase.com and choose **New project**.
2. Give it a name, such as `sparita-pasta`.
3. Set a strong **database password** and store it in a password manager. The
   app doesn't use it, but you need it to recover or move the database.
4. Choose a **region** close to Saudi Arabia, so the app responds quickly.
5. Wait until the project has finished setting up (a minute or two).

## Part 2: Turn on customer sign-in

Customers never see a login screen. The app signs each phone in with an
anonymous account, so their orders, reservations and meal stamps stay linked to
that phone.

1. Open **Authentication → Sign In / Providers**.
2. Turn on **Allow anonymous sign-ins** and save.

If this is off, the menu still loads, but customers can't place orders or
reservations. They see "We could not reach the restaurant…".

## Part 3: Create the database

The files in `supabase/migrations/` create all tables, security rules and
the starting menu. They must be run **in this order**:

| Order | File | What it creates |
|---|---|---|
| 1 | [`20261007000000_admin_foundation.sql`](migrations/20261007000000_admin_foundation.sql) | Branches, categories, the 36-dish menu, dish options, staff roles, orders |
| 2 | [`20261214000000_customers_orders_reservations.sql`](migrations/20261214000000_customers_orders_reservations.sql) | Customer profiles, reservations, loyalty points, promo codes, the menu photo store, and the checked functions the app uses to place orders and reservations |
| 3 | [`20261215000000_vat_and_restaurant_settings.sql`](migrations/20261215000000_vat_and_restaurant_settings.sql) | 15% VAT saved with every order (existing orders are filled in too), and the contact settings: WhatsApp, Instagram, Snapchat, TikTok and the VAT registration number |
| 4 | [`20261217000000_owner_deals_boxes_rewards.sql`](migrations/20261217000000_owner_deals_boxes_rewards.sql) | The owner's September wishes: deal prices (Flash Deals), the Boxes category with the Mystery Box and Family Box, the offers the admin sets (delivery fee, free delivery, free items by order total) and the meal card. Points are no longer given or spent |
| 5 | [`20261217100000_tables_and_delivery_apps.sql`](migrations/20261217100000_tables_and_delivery_apps.sql) | The table map for bookings (tables per branch, with seats, family section and place on the map; a table can't be double-booked within 2 hours) and the delivery app links shown on Home |
| 6 | [`20261219000000_dish_ratings.sql`](migrations/20261219000000_dish_ratings.sql) | Dish ratings: customers give 1 to 5 stars (and an optional comment) to dishes from their completed orders, the menu shows each dish's average, and admins can hide a rating |
| 7 | [`20261219100000_dine_in.sql`](migrations/20261219100000_dine_in.sql) | Dine-in orders: customers in the restaurant order to their table from the app and pay at the table. Each branch gets a dine-in switch (on by default), and orders keep the table number |
| 8 | [`20261219120000_order_status_and_hours.sql`](migrations/20261219120000_order_status_and_hours.sql) | Live order status (an "Out for delivery" step and the time of each step, so customers can follow their order) and ordering hours: each branch can take orders only during set hours (Saudi time) and can be paused; the database refuses orders while a branch is closed |

For each file:

1. Open the file on GitHub, choose **Raw**, then select all the text and copy it.
2. In Supabase, open **SQL Editor** and start a **New query**.
3. Paste the text and press **Run**.
4. Wait for "Success". Notices such as "does not exist, skipping" are normal.

Running a file a second time is safe; it doesn't create duplicates.

**Check it worked.** Run this in a new query:

```sql
select
  (select count(*) from public.menu_items) as dishes,
  (select count(*) from public.branches) as branches,
  (select count(*) from public.categories) as categories,
  (select count(*) from public.restaurant_settings) as settings,
  (select count(*) from public.restaurant_tables) as tables,
  (select count(*) from public.dish_ratings) as ratings;
```

You should see `38` dishes, `2` branches, `6` categories, `1` settings row,
`0` tables and `0` ratings. The owner adds the tables in the admin area (Part 7, step 7).

After file 8, this should show `1`, `2` and `2`:

```sql
select
  (select count(*) from information_schema.columns
    where table_schema = 'public' and table_name = 'orders'
      and column_name = 'status_history') as order_status_steps,
  (select count(*) from information_schema.columns
    where table_schema = 'public' and table_name = 'branches'
      and column_name in ('weekly_hours', 'orders_paused')) as ordering_hours,
  (select count(*) from pg_trigger
    where tgname in ('orders_track_status', 'orders_reject_when_closed')) as checks;
```

Branches keep taking orders at any time until the owner sets ordering hours
in Admin > Branches.

**Already set up before December 2026?** If you ran files 1 and 2 earlier,
you only need to run the files you haven't run yet (3, 4, 5, 6, 7 and 8). Your existing
orders get their VAT filled in automatically.

**Review the starting data with the owner.** The menu, prices, Arabic names,
photos and branch details were copied from the demo app. Check them before
going live. Admins can edit dishes and branches in the app's admin area once
it is connected.

## Part 4: Create the owner's admin account

1. Open **Authentication → Users** and choose **Add user → Create new user**.
2. Enter the owner's email and a strong password, tick **Auto Confirm User**,
   and create the user.
3. In **SQL Editor**, run the following. Replace `OWNER_EMAIL` with the email
   from step 2 and keep the quotes:

   ```sql
   insert into public.user_roles (user_id, role)
   select id, 'admin' from auth.users where email = 'OWNER_EMAIL'
   on conflict (user_id) do update set role = excluded.role, branch_id = null;
   ```

4. Check that it worked:

   ```sql
   select u.email, r.role, r.branch_id
   from public.user_roles r join auth.users u on u.id = r.user_id;
   ```

   The owner's email should be listed with the role `admin`. If it is
   missing, the email in step 3 didn't match the user exactly, so check the
   spelling and run step 3 again.

Admins can see every branch's orders and reservations, edit the menu, dish
options and branches, and change any status. Passwords are never stored in the
app. If the owner forgets theirs, use Supabase's password reset.

## Part 5: Add staff accounts (optional)

Staff see and update orders and reservations for **their own branch only**.

1. Create each staff user as in Part 4, steps 1–2.
2. Run the following. Replace `STAFF_EMAIL`, and use the branch code `al_nuqra`
   (Al-Nuqra) or `al_suwaifla` (Al-Suwaifla):

   ```sql
   insert into public.user_roles (user_id, role, branch_id)
   select id, 'staff', 'al_nuqra' from auth.users where email = 'STAFF_EMAIL'
   on conflict (user_id) do update
   set role = excluded.role, branch_id = excluded.branch_id;
   ```

To remove someone's access:

```sql
delete from public.user_roles
where user_id = (select id from auth.users where email = 'STAFF_EMAIL');
```

Roles can only be changed here, never from inside the app.

## Part 6: Run the app connected to Supabase

From the project folder, replace the two values with your own (see "Keep
these values safe" at the top) and run:

```bash
flutter run -d chrome --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

To run on a connected Android phone or emulator, replace `chrome` with the
device name shown by `flutter devices`.

To build the website version for hosting:

```bash
flutter build web --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

**How to tell it is connected:** at checkout, the note at the top says "Your
order is sent to the restaurant…" instead of "Demo preview only…". If you still
see the demo note, the two values were not passed in. Check that both
`--dart-define` parts are in the command and spelled exactly as above.

---

## Part 7: Test everything before going live

Use two devices or browser windows if you can: one as a **customer** and one as
**staff**. A private/incognito browser window counts as a separate phone.

### 1. Customer places an order
1. As a customer, add a dish to the cart and open checkout.
2. Choose **Personal Pickup**, enter a name and a Saudi mobile number such as
   `0551234567`, pick a branch, and choose **Cash**.
3. Place the order.

**Expected:** "Order confirmed" with an order number like `SP-1A2B3C4D` and
the text "Your order was sent to the restaurant."

### 2. Staff see the order
1. On the staff device, open **Profile → Restaurant admin** (or tap the admin
   button on the home screen) and log in with the owner's email and password.
2. Open **Orders**.

**Expected:** the order appears with the customer's name, phone and total.
A staff account for the *other* branch should **not** see it.

### 3. Status changes and the meal card
1. As staff, change the order to **Confirmed**, then **Preparing**, **Ready**
   and **Completed**.
2. On the customer device, leave the app and return to it (or reopen checkout).

**Expected:** the customer's meal card on Home gains one stamp. A completed or
cancelled order can't be changed again; this stops a stamp being given twice.

### 4. Offers and the free meal
1. As the owner (admin), open **Restaurant admin → Offers**. Set the delivery
   fee, the order total for free delivery and the free items, then press
   **Save offers**.
2. As a customer, add enough dishes to pass one free item's order total and
   choose **Delivery** at checkout.

**Expected:** checkout lists the free item at SAR 0.00 and shows the delivery
fee, or "Free" once the order reaches the free delivery total. The order in
**Orders** has the free item as its own line, so the kitchen sees it.

To test the free meal, give a test customer enough stamps in SQL Editor with
the phone number they used (6 is the default number of meals):

```sql
update public.profiles set meal_stamps = 6
where phone = '+966551234567';
```

Then, as that customer, press **Use my free meal** on Home and place an order.
**Expected:** the most expensive dish is free and the card goes back to 0. If
staff then **cancel** that order, the stamps come back.

### 5. VAT on the order
1. As a customer, open the cart and then checkout.

**Expected:** both show **Subtotal excl. VAT**, **VAT 15%** and **Total incl.
VAT**. The total is the same as the menu prices, because menu prices already
include VAT. On the staff device, the order in **Orders** shows the same VAT
line. To check the stored amounts, see "Check the data directly" below.

### 6. Contact links and VAT number
1. As the owner (admin), open **Restaurant admin → Contact & VAT**.
2. Enter the real WhatsApp number, the TikTok link and the VAT registration
   number (15 digits that start and end with 3), then press **Save**.
3. As a customer, open **Profile** and look at **Contact & Social Media**.
   Then reopen checkout.

**Expected:** the WhatsApp button opens a chat with the new number, TikTok
opens the new link, and the VAT number appears on the Profile tab, at checkout
and on the order confirmation. A customer phone may need the app reopened to
see the change. A staff (non-admin) account can't open this tab.

Each branch's **Google Maps** button uses the branch's map field (**Restaurant
admin → Branches → Edit**). Paste the branch's share link from Google Maps
(it starts with `https://maps.app.goo.gl/`) for an exact pin; plain address
text is searched instead.

### 7. Tables and reservation
1. As the owner (admin), open **Restaurant admin → Tables**. Pick the branch,
   then tap an empty place on the map (or **Add a table**). Enter the table
   number, the seats, and whether it is in the family section, then press
   **Save table**. Add every table in the hall the same way; tap a table to
   change or move it. Switch off **Shown to customers** for a table that is
   out of use. Until a branch has tables, customers simply don't see the map
   and the restaurant chooses the table, as before.
2. As a customer, open **Reserve**, choose a future date and time, fill in
   name, phone and branch. Under **Your table**, choose **Pick on the map**,
   tap a free table, and confirm.
3. On a second phone (or after the first booking), pick the same branch, date
   and time.

**Expected:** "Reservation request sent" with a number like `RS-1A2B3C4D` and
the table number. In the admin area, **Reservations** shows the booking with
the name, phone, branch and table. Staff can set it to Confirmed, Completed,
No-show or Cancelled. In step 3 the same table shows as **Booked**; a table
stays booked for 2 hours either side of the booking time, unless the booking
is cancelled. Tables too small for the party, or outside the family section
when the customer asks for it, show as **Not suitable**.

### 7b. Delivery apps
1. As the owner, open **Restaurant admin → Contact & VAT**, scroll to
   **Delivery apps** and press **Add a delivery app**.
2. Enter the app's name (for example Jahez or HungerStation) and the
   restaurant's own page link in that app (it must start with `https://`),
   then press **Save**. Switch off **Shown on Home** to hide an app without
   deleting it.
3. As a customer, open **Home**.

**Expected:** an **Also on delivery apps** card with an **Order on …** button
for each app that is switched on. Each button opens that app's link. With no
apps added, the card doesn't show.

### 7c. Dish ratings
1. As staff, mark the order from step 1 **Completed** (if it isn't yet).
2. As the customer, open **Profile → Rate your dishes**. The dishes from that
   order are listed. Press **Rate**, choose the stars, add a comment if you
   like, and press **Save rating**.
3. Open **Menu** and find that dish.
4. As the owner, open **Restaurant admin → Ratings**.

**Expected:** the dish shows its average stars and the number of ratings, for
example **4.0 (1)**. Admin → Ratings lists the rating with its comment and
order number. Pressing **Hide** removes it from the dish's average (the menu
shows the new figure after the menu reloads); **Show** puts it back. Customers
never see comments. A dish from an order that isn't completed yet can't be
rated.

### 7d. Dine-in order
1. Make sure the branch has at least one table (step 7) and that
   **Restaurant admin → Tables → Dine-in orders** is on.
2. As a customer, add a dish and open **Checkout**. Choose **Dine-in**.
3. Tap a table on the map, fill in name and phone, and press **Place Order**.
4. As staff, open **Restaurant admin → Orders**.

**Expected:** checkout shows no address and no delivery fee, and says to pay
at the table. Without a table it says "Please choose your table." The order
shows **Dine-in · Table N** in Orders, and the kitchen ticket prints
**TABLE N** at the top. When **Dine-in orders** is off, or the branch has no
tables switched on, customers don't see the Dine-in choice.

### 8. Arabic
Switch the app to Arabic and repeat steps 1, 5, 7, 7b, 7c and 7d.

**Expected:** all text is in Arabic and laid out right to left.

### Check the data directly (optional)
In SQL Editor:

```sql
-- Latest orders, with the VAT inside each total
select order_number, status, customer_name, customer_phone,
       total_sar, vat_sar, total_excl_vat_sar, created_at
from public.orders order by created_at desc limit 10;

-- Contact links and VAT number
select * from public.restaurant_settings;

-- Latest reservations
select reservation_number, status, customer_name, reservation_date,
       reservation_time, guests, branch_id
from public.reservations order by created_at desc limit 10;

-- Customers and their points
select full_name, phone, loyalty_points, updated_at
from public.profiles order by updated_at desc limit 10;
```

---

## If something goes wrong

| What you see | Likely cause | What to do |
|---|---|---|
| Checkout still says "Demo preview only" | The two values were not passed in | Run the command from Part 6 again with both `--dart-define` values |
| Admin area shows demo orders and no login form | Same as above | Same as above |
| Customer sees "We could not reach the restaurant…" | Anonymous sign-ins are off, or no internet | Turn on anonymous sign-ins (Part 2) and check the connection |
| Admin login says "Access not granted" | The account has no role | Run the role command from Part 4 or 5 for that email |
| Staff see no orders | The orders are for another branch | Check the staff member's branch code (Part 5) |
| Menu shows only demo dishes | The migrations were not run, or failed | Run Part 3 again and check the counts |
| **Contact & VAT** says "Settings not found" | File 3 was not run | Run file 3 from Part 3 |
| **Offers** says "Offer settings not found" | File 4 was not run | Run file 4 from Part 3 |
| **Tables** says "Tables not set up", or **Contact & VAT** says to run the tables and delivery apps migration | File 5 was not run | Run file 5 from Part 3 |
| **Ratings** says "Ratings not set up", or customers see "Ratings are not available yet" | File 6 was not run | Run file 6 from Part 3 |
| Customers don't see **Dine-in**, or the **Dine-in orders** switch won't stay on | File 7 was not run, the switch is off, or the branch has no tables switched on | Run file 7 from Part 3, turn the switch on, and add a table |
| A customer sees "That table is not taking orders right now" | The table was switched off or deleted after the customer opened checkout | Expected. The customer picks another table |
| A customer sees "That table was just booked for this time" | Someone else booked that table for a time within 2 hours | Expected. The customer picks another table |
| Saving **Contact & VAT** says it was not saved | The account is staff, not admin | Log in with the owner's admin account (Part 4) |
| "Something in your cart is no longer available" | A dish or option was switched off in the admin area | Expected. The customer removes it and tries again |
| "You have placed several orders in a short time" | More than 5 orders in 10 minutes from one phone | Expected spam protection. Wait 10 minutes |
| A reservation says "You already have 3 upcoming reservations" | Spam protection: at most 3 upcoming bookings per phone | Staff can mark old bookings Completed or Cancelled |

## Before going live

- Check the menu, prices, photos, branch phone numbers and opening hours with
  the owner (Part 3).
- Give staff accounts only to people who handle orders. Each one sees customer
  names and phone numbers for their branch.
- Consider turning on Supabase's bot protection (CAPTCHA) and checking the
  rate limits under **Authentication**, because anyone who opens the app gets
  an anonymous account.
- Replace the placeholder WhatsApp number (`+966 50 000 0000`) and add the
  TikTok link and VAT registration number in **Contact & VAT** (Part 7, step 6).
- Confirm with the restaurant's accountant that menu prices include VAT. The
  app treats them that way (Saudi rules require prices shown to customers to
  include VAT), so it shows the VAT inside the total rather than adding 15%.
- Set the delivery fee in **Offers**. It starts at 0 SAR, so free delivery
  isn't shown to customers until there is a fee to waive.
- Set the real prices of the Mystery Box and Family Box in **Menu**. The
  starting prices (50 and 120 SAR) are placeholders.
- Make sure the owner, not a developer, controls the Supabase account's email,
  password reset and billing.

## What is not included yet

- **Online card payments.** Customers pay by cash or card when they receive
  the order. Online payment needs a payment provider and is a separate task.
- **ZATCA e-invoices.** The app shows and stores VAT, but it does not issue
  official electronic tax invoices (with a QR code) to ZATCA. That needs an
  e-invoicing provider and is a separate task.
- **Promo codes.** The table exists, but customers can't enter a code in
  connected mode yet. `DEMO10` only works in demo mode.
- **Menu photo uploads from the admin area.** The photo store exists, but the
  app doesn't upload to it yet, so a photo picked in the admin area is not
  saved. The admin area says so when it happens.
- **Customers viewing their history.** Customers can't yet see their past
  orders or cancel their own reservations in the app. The database already
  supports cancelling.
- **Moving to a new phone.** Anonymous accounts belong to one phone. If the
  app is reinstalled, its data is cleared, or a staff member logs in to the
  admin area on that phone, the phone gets a new, empty customer account. Past
  orders and points stay in the database but aren't linked to the new account.
  Letting customers save a permanent account (for example, by phone number)
  would fix this later.
