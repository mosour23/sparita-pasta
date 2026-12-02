# Sparita Pasta Ordering App — Project Report

- **Report date:** 1 December 2026
- **Project type:** Flutter customer ordering prototype with an admin interface
- **Code baseline:** `95424d3170f5f908ff8b0de4e0980b33d081a467` (29 November 2026), with the working-tree fixes listed below reviewed on 1 December 2026.
- **Review scope:** Code review, Flutter analysis, and widget tests. No release build or physical-device check was performed for the working-tree fixes.
- **Historical local preview:** `http://127.0.0.1:8768/#/admin` (localhost; available only on the original machine while that server is running).

## Executive summary

The project is a Flutter app branded for Sparita Pasta. Customers can browse a sample menu, search dishes, choose item options, manage a cart, make a demo reservation, and walk through a checkout preview. The profile page contains restaurant branches and contact links. A staff/admin area is built into the same app. English and Arabic are supported, although some screens and much of the sample catalog remain English-only.

The app has two data modes:

- **Local demo:** Uses bundled sample data. The admin screen is labeled “Demo”; menu, branch, and order changes are temporary and reset when the app reloads. Checkout stores demo orders in session memory so they appear in Admin → Orders, but it does not send orders to the restaurant or take payment.
- **Supabase-connected:** The code supports Supabase Auth and Postgres for the catalog, branch data, and staff/admin access. It reads the URL and publishable key from compile-time Dart defines; no project credentials are committed, so a restaurant-owned project connection cannot be confirmed from this repository.

The 31 October 2026 report recorded a local Flutter web release build and an ARM64 debug APK launch on a Samsung SM-S916B running Android 16/API 36. Those are historical checks and were not repeated against the repository revision listed above. The app remains suitable for demos, but it cannot accept live orders or payments. The current Android release configuration uses debug signing and the generic `com.example.restaurant_ordering_app` application ID, so it is not store-ready.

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

**Checkout is still a demo.** In Local Demo Mode, checkout creates an order containing the cart items, totals, customer and delivery/pickup details, and selected branch. The order appears in the Admin Orders tab, where its status can be changed; it remains in process memory only. With Supabase configured, checkout still does not insert an order: it shows a demo confirmation and clears the cart. Delivery fees are set to zero and excluded from totals. Cash and card-at-handoff are handoff choices and collect no card details. The local demo also offers Mada, Visa/Mastercard, Google Pay, and Apple Pay preview choices. The card fields disable autofill and suggestions and do not save or send entered values. No payment is processed. Reservation submissions also use the in-memory demo repository, including when Supabase is configured.

### Profile, language, and contact

- The interface can be switched between English and Arabic; the language preference is saved locally.
- The reservation screen currently uses hard-coded English text, and the bundled dish catalog is mostly English.
- Branch information can include localized names, addresses, and opening hours.
- Phone, WhatsApp, map directions, Instagram, and Snapchat buttons use configured links.
- The currently seeded branch/contact details and translations should be confirmed by the owner before launch. The bundled dish catalog is mostly English and should receive verified Arabic names and descriptions.

## Admin area

The customer app and admin interface share one Flutter app. The Profile page has **Restaurant admin** under Staff access.

### Local demo mode

When the Supabase client is unavailable, the admin route opens a clearly labeled preview dashboard as an admin. A missing configuration or failed Supabase initialization leaves the client unavailable. The preview only changes in-memory demo data, but production builds should fail closed and enable this route only through an explicit demo/development setting.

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

The Admin Reservations tab is present in Supabase-connected mode, but reservation data remains session-only in local memory. The customer reservation screen always saves through the demo repository, and the migration has no reservations table.

The current database has no customer order-insert policy, by design. The admin Orders tab can display orders already in the database, but checkout cannot create them. Catalog and branch providers fall back to bundled sample data when Supabase reads fail; Home shows a catalog load error with a Retry action, while the bundled values can still be displayed.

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

The numbered items below preserve prior project history. The build and device checks in items 9 and 14 predate the repository revision reviewed for this report.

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
16. Updated this report on 1 December 2026 to describe repository revision `95424d3170f5f908ff8b0de4e0980b33d081a467`, including its current demo-only order/reservation behavior, Android release configuration, and committed QA assets.
17. Fixed checkout/payment footer and summary overflows and Profile heading overflow. Added bilingual widget coverage for loyalty badge spacing, the existing required-field validation and confirmation data binding, and 360×800 tab/navigation behavior; corrected RTL presentation. Fixed Admin Orders/Reservations/Branches reload callbacks that returned Futures from `setState`, and aligned reservation tests with the current map-backed repository and widgets.
18. Fixed the zero-height checkout/payment scroll viewport: the sticky footer's centered `Row` expanded to the screen's full height. The footer now measures to its content while preserving the flexible price/button layout. Added required-value guards and confirmation field/reference layout coverage; fixed category chip intrinsic widths, Home's dynamic cart-bar scroll clearance, Cart's duplicate notes header and undersized steppers, and dish-option price labels. Profile branch text is normalized and empty English hours use the visible daily-hours fallback. Added 360×800 widget tests in English and Arabic plus repaired the local-payment integration tests to follow the current labels, route, and viewport.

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
- `test/` — Flutter widget tests for local demo flows, screens, and layout/navigation behavior.
- `.maestro/sparita_qa_flow.yaml` — UI flow for menu/cart, checkout validation and demo confirmation, reservation navigation, and language switching.

## Verification and development environment

- On 1 December 2026, `flutter analyze --no-pub` reported 70 info-level style/deprecation diagnostics and no warning/error diagnostics. The CLI returned exit code 1 because it reports info-level findings; these are not all specific to the screens changed here.
- The full `flutter test --no-pub` suite passed all 30 tests. Coverage includes the checkout/payment route and local payment flows, empty-submit validation, confirmation field binding, Home category widths and cart-bar clearance, Cart state after returning from checkout, dish-option price tags, and Profile branch/hours in English and Arabic. The P0 layout tests use a 360×800 viewport and check larger text scaling on checkout/payment.
- No physical-device or browser screenshot check was performed for these working-tree changes. The Flutter wrapper was denied by this Windows environment, so Flutter commands were invoked through the bundled Flutter tool snapshot with `--no-pub`. A normal pub-enabled invocation is constrained by this environment's Windows plugin-symlink restriction.
- The `flutter.bat` wrapper was denied by this Windows environment, so Flutter commands were invoked through the bundled Flutter tool snapshot with `--no-pub`. The normal pub-enabled test invocation also hit the environment's Windows plugin-symlink restriction.
- The repository contains a Maestro UI flow at `.maestro/sparita_qa_flow.yaml`; its presence does not confirm that it passes on this working tree.
- The earlier report recorded a successful local Flutter web release build, an ARM64 debug APK launch on one Android 16 device, and analyzer runs on selected Dart files. Those results predate the current revision and have not been revalidated here.
- The Android release block in `android/app/build.gradle.kts` currently uses the debug signing configuration. The application ID and Android display label are still generic Flutter project values. No store-signed Android app bundle or iOS/App Store build is verified.
- The localhost preview URL above is historical and is not a published site.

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
8. Replace debug signing, set the production Android application ID and display label, resolve any current SDK/toolchain blockers, and build/install/test a signed release app. The historical debug APK launch on one Android 16 phone does not verify release packaging or broader device compatibility.
9. For an iOS release, build and test on macOS and configure Apple signing/provisioning separately.
10. Add customer-facing privacy/support information appropriate to the final data collection and order flow; add notifications only if the owner wants that feature.

## Bottom line

One store app can serve both customers and the restaurant team. Customers use the ordering screens; the owner/staff open **Profile → Restaurant admin** and sign in to the same app when Supabase is configured. The role-aware admin UI and database foundation exist, but a production Supabase project, live order and reservation submission, server-side price validation, payment integration, a production demo-mode safeguard, and Android release signing are still needed before accepting real orders.
