# Sparita Pasta Ordering App — Project Report

**Report date:** 24 October 2026
**Project type:** Flutter customer ordering prototype with an admin interface  
**Current preview:** [Open the local admin preview](http://127.0.0.1:8768/#/admin)

## Executive summary

The project is a bilingual Flutter app branded for Sparita Pasta. Customers can browse a sample menu, search dishes, choose item options, manage a cart, and walk through a checkout preview. The profile page contains restaurant branches and contact links. A staff/admin area is built into the same app.

The app has two data modes:

- **Local demo:** Uses bundled sample data. The admin screen is labeled “Demo”; menu, branch, order, and order-status changes are temporary and reset when the app reloads. A confirmed checkout creates an in-memory order that appears in Admin > Orders.
- The demo offers Cash on Delivery, Visa / Mastercard, Google Pay, and Apple Pay choices. These choices only demonstrate the flow; no real payment is processed and card details are not saved.
- **Supabase-connected:** Uses Supabase Auth and Postgres for the catalog, branch data, and staff/admin access. This mode is implemented in the code but is **not connected to a restaurant-owned Supabase project yet**.

The local Flutter web release build was compiled and opened in the browser. An x64 Android release APK was also installed and launched in the Pixel_7 emulator; its Home screen rendered successfully. The current app is suitable for a demo, but it is not ready to accept live orders or payments.

## What customers can do

### Home and menu browsing

- View Sparita Pasta branding, featured dishes, menu items, and categories.
- Find search and category controls near the top of Home for quicker browsing.
- Filter dishes by category and search by dish name.
- View menu photography bundled in `assets/`; image widgets handle local images, SVG assets, and network URLs.
- When Supabase is connected, the app reads active categories and available menu items from the database. Without a connection, it uses the bundled sample catalog.

### Dish options and allergens

- Browse sample pasta styles, sauces, and extras when using demo data. These sample choices and their prices still need restaurant approval.
- In the connected mode, menu option groups can be configured as single-choice or multiple-choice, with required selections and extra prices.
- The dish sheet displays allergen codes when supplied. If none are available, it tells customers to contact the restaurant about allergies. The restaurant must provide and verify the actual allergen data.

### Cart and checkout preview

- Add items and selected options to the cart, adjust quantities, and add item-level or kitchen instructions.
- Choose delivery, personal pickup, or car pickup; choose a branch; and enter customer and delivery details where applicable.
- Review the items, discounts, delivery information, selected branch, and total in a confirmation screen.
- Loyalty rewards and points can be demonstrated. The app labels the displayed point balance as sample data, not a real customer account balance.
- Preview a table reservation by selecting a date, time, and party size, with an option to request the Family Section (Privacy). The confirmation is demo-only and is not submitted to the restaurant.
- The sample balance starts at 320 points; points are not tied to a signed-in customer.

**Checkout is still a demo.** Confirming an order saves its items, total, customer and delivery/pickup details, and chosen payment method to shared in-memory state. The order appears in the Admin Orders tab, where its status can be changed during the current app session. It is not sent to the restaurant or database and is cleared when the app restarts. Delivery fees are not configured and are excluded from totals. Cash on Delivery, Visa / Mastercard, Google Pay, and Apple Pay are demo choices only; the app does not process payments or retain card details.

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
- The seeded branches can be edited for the current session.
- Changes live only in memory and reset on reload. They do not update the customer catalog.
- Confirmed demo checkout orders appear immediately in Orders with their items, total, delivery details, and payment method. Staff can change the order status; the order and status are held in memory and reset when the app restarts.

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

The migration seeds five categories, two branches, and 36 sample menu items. Those records are examples and must be verified for current prices, photos, translations, availability, allergens, and option prices.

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
11. Implemented the end-to-end local demo order flow from customer checkout to Admin Orders, including in-memory order/status sync, Cash on Delivery, and a scrollable payment screen with Visa / Mastercard, Google Pay, and Apple Pay demo options. No real payment is processed or card data retained.
12. Expanded the local demo catalog with Appetizers, Snacks, and Sauces samples; added live search results, popular-item suggestions, and a clear empty state; and added a prominent loyalty balance plus the DEMO10 coupon with discount details saved to local demo orders.

13. Added an English table reservation preview with date and time pickers, a guest counter, and a Family Section (Privacy) switch; confirmation is demo-only and is not submitted to a backend.

14. Elevated the Home, cart, checkout, reservation, and Admin experience with consistent card styling, softer shadows, responsive content widths, polished empty and success states, page transitions, and tap feedback. The reservation screen saves session-only requests for Admin status management.

15. Fixed phone demo issues found in the code review: card expiry now auto-inserts `/` from a numeric keypad, the Home AppBar hides its brand text on narrow screens and no longer shows a no-op notification button, admin dialog controllers are disposed after the closing transition, and checkout contact fields disable personal-data autofill.
16. Fixed narrow dish-row overflow with a bounded price and add-button column, replaced the profile's Instagram and Snapchat icons with Font Awesome icons, added gallery image selection and thumbnails to Admin menu editing, and added Apple Pay and Google Pay demo choices to Checkout that open the existing Payment screen. The date, time, guest-count, and Family Section reservation form was already present in this local copy.

## Important files

- `lib/main.dart` — app initialization, providers, localization, and routes.
- `lib/screens/home_screen.dart` — Home and browsing layout.
- `lib/screens/search_screen.dart` — dish search.
- `lib/screens/cart_screen.dart` and `lib/providers/cart_provider.dart` — cart state and item notes.
- `lib/screens/checkout_screen.dart` — local checkout and demo confirmation.
- `lib/screens/payment_screen.dart` — demo card and wallet choices, card form, and local order confirmation.
- lib/screens/reservation_screen.dart — English reservation form and local demo confirmation preview.
- lib/models/reservation.dart — local reservation data model.
- `lib/screens/profile_screen.dart` — language, staff entry, branches, and contact links.
- `lib/screens/admin_screen.dart` — admin login, demo banner, orders, reservations, menu, options, and branches.
- `lib/data/admin_repository.dart` — Supabase operations and in-memory demo data.
- `lib/data/supabase_config.dart` — Supabase URL/key configuration and initialization.
- `lib/providers/catalog_provider.dart` and `lib/providers/branch_provider.dart` — live database reads with bundled fallback data.
- `lib/models/` and `lib/widgets/` — menu, branch, image, and reusable UI components.
- `assets/` — local restaurant photos and brand assets.
- `supabase/README.md` — owner/admin database setup instructions.
- `supabase/migrations/20261007000000_admin_foundation.sql` — database schema, roles, policies, RPC, and sample data.

## Verification and development environment

- Flutter static analysis after the UI sync reported no code errors; it exits nonzero because 57 info-level style and deprecation findings remain across the project.
- The refreshed Dart files were formatted. No web build or automated tests were run for this UI sync.
- `dart analyze` on the updated payment screen reported **no issues**; the Flutter web build completed successfully after the payment-screen update.
- The earlier local order-flow widget run passed the cash path; the card path found no rendered fields while the payment page was blank. The payment page has since been rebuilt with a scrollable layout and the Flutter web build succeeds, but the widget flow has not been rerun. No integration tests were run.
- `flutter build web --release` completed successfully after the menu thumbnail fix.
- The local release preview is served at `http://127.0.0.1:8768/`. This is a localhost preview on this computer, not a public website.
- The JDK path was set to Android Studio’s bundled JBR. The SDK licenses were accepted when `sdkmanager.bat --licenses` was run through `cmd.exe`, but the last Flutter Doctor output still showed Flutter receiving “Access is denied” when it tried to launch `sdkmanager.bat` itself.
- The last supplied Flutter Doctor output listed Windows, Chrome, and Edge, but no connected Android phone or emulator. It also showed a Visual Studio C++ workload warning, which affects Windows desktop builds rather than the web preview.
- Built the x64 Android release APK at `build/app/outputs/apk/release/app-release.apk`, installed it on the Pixel_7 x86_64 Android 37 emulator, and launched it. The app reached its Home screen and displayed bundled menu images. This confirms a local emulator launch; store signing, a Play App Bundle, and end-to-end interaction checks remain outstanding.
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
7. Confirm all menu data, translations, imagery, allergens, option prices, branch addresses/hours, and phone/WhatsApp/map links with the restaurant owner.
8. Resolve the Android SDK license-tool issue, start an Android emulator or connect a device, and build/install/test the release app. Configure signing and store assets before uploading to Play.
9. For an iOS release, build and test on macOS and configure Apple signing/provisioning separately.
10. Add customer-facing privacy/support information appropriate to the final data collection and order flow; add notifications only if the owner wants that feature.

## Bottom line

One store app can serve both customers and the restaurant team. Customers use the ordering screens; the owner/staff open **Profile → Restaurant admin** and sign in to the same app. The role-aware admin UI and database foundation exist, but the Supabase project, live order submission, payment integration, production demo-mode safeguard, store signing, and Play App Bundle are still needed before accepting real orders.
