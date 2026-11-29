# Sparita Pasta Ordering App — Project Report

**Report date:** 31 October 2026  
**Project type:** Flutter customer ordering prototype with an admin interface  
**Current preview:** [Open the local admin preview](http://127.0.0.1:8768/#/admin)

## Executive summary

The project is a bilingual Flutter app branded for Sparita Pasta. Customers can browse a sample menu, search dishes, choose item options, manage a cart, and walk through a checkout preview. The profile page contains restaurant branches and contact links. A staff/admin area is built into the same app.

The app has two data modes:

- **Local demo:** Uses bundled sample data. The admin screen is labeled “Demo”; menu, branch, and order changes are temporary and reset when the app reloads. Checkout stores demo orders in session memory so they appear in Admin → Orders, but it does not send orders to the restaurant or take payment.
- **Supabase-connected:** Uses Supabase Auth and Postgres for the catalog, branch data, and staff/admin access. This mode is implemented in the code but is **not connected to a restaurant-owned Supabase project yet**.

The local Flutter web release build was compiled and opened in the browser. An ARM64 debug APK was also built, installed over USB on the connected Samsung SM-S916B (Android 16/API 36), and launched to the Home screen. The current app is suitable for a demo, but it is not ready to accept live orders or payments. Android release signing and store readiness have not been verified.

## What customers can do

### Home and menu browsing

- View Sparita Pasta branding, featured dishes, menu items, and categories.
- Find search and category controls near the top of Home for quicker browsing.
- Filter dishes by category and search by dish name.
- View menu photography bundled in `assets/`; image widgets handle local images, SVG assets, and network URLs.
- When Supabase is connected, the app reads active categories and available menu items from the database. Without a connection, it uses the bundled sample catalog.

### Dish options

- Browse sample pasta styles, sauces, and extras when using demo data. These sample choices and their prices still need restaurant approval.
- In the connected mode, menu option groups can be configured as single-choice or multiple-choice, with required selections and extra prices.
- Allergen information is not displayed in dish details because the restaurant does not provide verified allergen data.

### Cart and checkout preview

- Add items and selected options to the cart, adjust quantities, and add item-level or kitchen instructions.
- Choose delivery, personal pickup, or car pickup; choose a branch; and enter customer and delivery details where applicable.
- Review the items, discounts, delivery information, selected branch, and total in a confirmation screen.
- Loyalty rewards and points can be demonstrated. The app labels the displayed point balance as sample data, not a real customer account balance.
- The sample balance starts at 320 points; points are not tied to a signed-in customer.

**Checkout is still a demo.** In Local Demo Mode, checkout creates an order containing the cart items, totals, customer and delivery/pickup details, and selected branch. The order appears in the Admin Orders tab, where its status can be changed; it remains in memory for the current app session only. It is not sent to the restaurant or database. Supabase-connected checkout still does not submit live orders. Delivery fees are not configured and are excluded from totals. Cash and card-at-handoff are handoff choices and collect no card details. The local demo also offers Visa/Mastercard, Google Pay, and Apple Pay preview choices. The card fields show dummy examples, disable autofill and suggestions, and do not save or send entered values. No payment is processed.

### Profile, language, and contact

- The interface can be switched between English and Arabic; the language preference is saved locally.
- Branch information can include localized names, addresses, and opening hours.
- Phone, WhatsApp, map directions, Instagram, and Snapchat buttons use configured links.
- The currently seeded branch/contact details and translations should be confirmed by the owner before launch. The bundled dish catalog is mostly English and should receive verified Arabic names and descriptions.

## Admin area

The customer app and admin interface share one Flutter app. The Profile page has **Restaurant admin** under Staff access.

### Local demo mode

When Supabase is not configured, the admin route opens a clearly labeled preview:

- Shows Orders, Reservations, Menu, and Branches tabs.
- The sample menu can be added to or edited; availability can be toggled; option groups and choices can be demonstrated.
- The Add/Edit Item dialog can choose a gallery image and preview it. Local demo thumbnails keep the selected image bytes for the current session. Supabase mode still needs a Storage bucket and upload policy before a picked image can be shared with customers.
- The seeded branches can be edited for the current session.
- Changes live only in memory and reset on reload. They do not update the customer catalog.
- Demo checkout creates session-only orders with customer, cart, price, branch, and delivery/pickup details. Orders appear in the Orders tab immediately, and admins can change their status. The session data resets when the app reloads.

This mode is for review and demonstrations; it is not a live management system.

### Supabase-connected mode

When the app has a Supabase URL and publishable key, staff sign in with their provisioned email/password. The app checks the signed-in user’s role:

- **Admin:** Can add/edit menu items, toggle availability, add option groups and choices, edit existing branch records, and view/update order statuses.
- **Staff:** Can access orders permitted for their assigned branch and update statuses. The interface limits menu and branch management to admins.
- Accounts and roles are provisioned through Supabase; the app does not have an in-app staff registration flow.
- Categories are read and used for menu assignment, but the admin UI does not currently add/edit categories. Branch records can be edited, but not added or deleted from the app.

The Admin Reservations tab is present in Supabase-connected mode, but reservation data remains session-only in local memory for now.

The current database has no public order-insert policy, by design. The admin Orders tab can display orders already in the database, but the current checkout cannot create those records.

## Data and security design

The migration in `supabase/migrations/20261007000000_admin_foundation.sql` defines:

- `branches`, `categories`, and `menu_items`
- `option_groups` and `option_choices`
- `user_roles`
- `orders` and `order_items`
- Helper functions for admin/staff checks, branch access, and order-status changes
- Row Level Security policies for public catalog reads, staff order access, and admin catalog/branch management

The migration seeds five categories, two branches, and 36 sample menu items. Those records are examples and must be verified for current prices, photos, translations, availability, and option prices. The database allergen field is not displayed in the customer dish details.

The Flutter client is designed to use a Supabase **publishable** key. Publishable keys are visible in shipped apps; database Row Level Security is what restricts access. A Supabase secret/service-role key must never be placed in the app or its build command. See the [Supabase API key guide](https://supabase.com/docs/guides/getting-started/api-keys) and [Row Level Security guide](https://supabase.com/docs/guides/database/postgres/row-level-security).

There is no connected customer account/loyalty service yet. Cart and sample loyalty state are client-side demo state, not per-customer records shared across devices.

## Work completed in this project

1. Added the optional English/Arabic language switch and saved the preference locally.
2. Moved search and category browsing higher on Home.
3. Added local/network/SVG image handling for the restaurant menu and fixed local asset thumbnails in the admin menu list.
4. Added item options, option pricing, instructions, branch selection, checkout review, and explicit demo-only labels.
5. Connected profile/checkout branch information and contact buttons to the branch data model.
6. Added demo labels to sample loyalty balances and made clear that checkout does not take a real payment.
7. Added the Supabase admin schema, role checks, row-level security policies, and setup documentation.
8. Added the admin login/dashboard flow for connected mode and a no-credentials local admin preview for owner review.
9. Built and ran the Flutter web release locally; verified the preview, menu images, and branch tab in the browser.
10. Synced the changed admin source files into the VS Code project at `C:\Users\sourm\OneDrive\Desktop\restaurant_app`.
11. Added a local-only payment preview with disabled autofill and suggestions, dummy card placeholders, and no card-data persistence or payment processing.
12. Implemented the End-to-End Local Demo Order Flow (Customer checkout to Admin dashboard status management).
13. Fixed phone demo usability issues: card expiry now auto-inserts `/` from a numeric keypad, the Home AppBar hides its brand text on narrow screens and no longer shows a no-op notification button, admin dialog controllers are disposed after the closing transition, and checkout contact fields disable personal-data autofill.
14. Built, installed, and launched the ARM64 debug APK on the connected Samsung SM-S916B Android 16 phone; verified that the Home screen appeared on the device.
15. Fixed narrow dish-row overflow by separating the flexible title/description/rating column from a bounded price and add-button column; added Font Awesome social icons, local gallery image picking with a demo thumbnail, and Apple Pay/Google Pay demo choices that open the existing Payment screen. The reservation form was already present and scrollable in this workspace.

## Important files

- `lib/main.dart` — app initialization, providers, localization, and routes.
- `lib/screens/home_screen.dart` — Home and browsing layout.
- `lib/screens/search_screen.dart` — dish search.
- `lib/screens/cart_screen.dart` and `lib/providers/cart_provider.dart` — cart state and item notes.
- `lib/screens/checkout_screen.dart` — local checkout and demo confirmation.
- `lib/screens/payment_screen.dart` — local-only payment preview; card values are not sent or stored.
- `lib/screens/profile_screen.dart` — language, staff entry, branches, and contact links.
- `lib/screens/admin_screen.dart` — admin login, demo banner, orders, menu, options, and branches.
- `pubspec.yaml` — application dependencies, including Font Awesome and image picker.
- `lib/data/admin_repository.dart` — Supabase operations and in-memory demo data.
- `lib/data/supabase_config.dart` — Supabase URL/key configuration and initialization.
- `lib/providers/catalog_provider.dart` and `lib/providers/branch_provider.dart` — live database reads with bundled fallback data.
- `lib/models/` and `lib/widgets/` — menu, branch, image, and reusable UI components.
- `assets/` — local restaurant photos and brand assets.
- `supabase/README.md` — owner/admin database setup instructions.
- `supabase/migrations/20261007000000_admin_foundation.sql` — database schema, roles, policies, RPC, and sample data.

## Verification and development environment

- `dart analyze` on the changed admin files reported **no errors**; it reported existing style/deprecation informational notices.
- The phone demo fixes were applied to this local workspace copy and the changed Dart files were formatted. No analyzer or automated tests were run for this copy.
- No automated widget or integration tests were run during this work.
- `flutter build web --release` completed successfully after the menu thumbnail fix.
- `flutter pub get` completed with `font_awesome_flutter 11.0.0` and `image_picker 1.2.4`; Dart formatting completed for the five edited screens/widgets.
- `dart analyze` on the five edited Dart files found no errors; it reported informational lints, including existing style and deprecation notices. No automated tests were run.
- The local release preview is served at `http://127.0.0.1:8768/`. This is a localhost preview on this computer, not a public website.
- Built `build/app/outputs/flutter-apk/app-debug.apk` for ARM64, installed it successfully on the connected phone (`R5CW42DWJCY`, model `SM-S916B`), and launched `com.example.restaurant_ordering_app`. Android reported it as the top resumed activity, and a device screenshot showed the Home screen. This was a debug build, not a signed store release.
- The JDK path was set to Android Studio’s bundled JBR. The SDK licenses were accepted when `sdkmanager.bat --licenses` was run through `cmd.exe`, but the last Flutter Doctor output still showed Flutter receiving “Access is denied” when it tried to launch `sdkmanager.bat` itself.
- An earlier Flutter Doctor output listed Windows, Chrome, and Edge before the phone was connected. The phone was later authorized and detected through ADB. Doctor also showed a Visual Studio C++ workload warning, which affects Windows desktop builds rather than Android or web builds.
- No Android App Bundle was built. The debug APK was installed and launched on one physical Android 16 device; Android release signing, store packaging, and broader device compatibility remain unverified.
- No iOS/App Store build was produced or tested.

## What remains before a public launch

1. The owner must recover/access the restaurant’s Supabase account, create or select the production project, run the migration, create the owner Auth user, and assign the `admin` role. Add staff accounts with the intended branch assignments.
2. Build the store release with that project’s URL and publishable key. For example:

   ```powershell
   flutter build appbundle --release `
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

   Use the publishable key only; do not provide a secret/service-role key to the mobile app.

3. Before store release, change the no-Supabase admin fallback so a production build fails closed instead of opening the local demo dashboard when configuration is missing. Keep demo mode available only for explicit development/demo builds.
4. Implement secure order submission: validate prices/options server-side, write order and item rows, define customer/staff access rules, and connect the customer checkout to the order API/RPC.
5. Decide and configure delivery zones, delivery charges, minimums, and branch-specific availability.
6. Integrate a payment provider if online card payment is required. The current app does not charge cards.
7. Confirm all menu data, translations, imagery, option prices, branch addresses/hours, and phone/WhatsApp/map links with the restaurant owner.
8. Resolve the Android SDK license-tool issue if it blocks automated release builds, configure signing, and build/install/test a release app. The debug APK ran on one Android 16 phone, but release packaging and store assets still need verification before Play submission.
9. For an iOS release, build and test on macOS and configure Apple signing/provisioning separately.
10. Add customer-facing privacy/support information appropriate to the final data collection and order flow; add notifications only if the owner wants that feature.

## Bottom line

One store app can serve both customers and the restaurant team. Customers use the ordering screens; the owner/staff open **Profile → Restaurant admin** and sign in to the same app. The role-aware admin UI and database foundation exist, but the Supabase project, live order submission, payment integration, production demo-mode safeguard, and Android release verification are still needed before accepting real orders.
