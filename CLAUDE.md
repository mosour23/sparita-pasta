# Sparita Pasta app: notes for Claude Code

Sparita Pasta is a bilingual (English and Arabic) Flutter ordering app for an
Italian restaurant in Hail, Saudi Arabia. Customers browse the menu, build a
cart, check out and reserve a table. Staff use the built in admin area for
orders, menu, branches and reservations. Prices are in SAR.

The owner does not write code by hand. Keep changes small, explain them in
plain words in the pull request, and never merge without their approval.

## Commands

```bash
flutter pub get
flutter analyze                 # should show no errors or warnings
flutter test                    # all tests must pass before a pull request
flutter run -d chrome           # run locally in demo mode
flutter build web --release     # web build
```

Connect Supabase only by passing values at build time:

```bash
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```

Without these values the app runs in local demo mode: sample catalog, orders
and reservations kept in memory, no payment taken. Never commit keys.

## Layout

- `lib/main.dart`: providers, theme, locale and routes (`/cart`, `/checkout`,
  `/profile`, `/search`, `/reservation`, `/admin`, `/rate-dishes`).
- `lib/screens/restaurant_tab_shell.dart`: bottom tabs Home, Menu, Reserve,
  Profile. Use `openTabOrRoute` to switch tab when inside the shell.
- `lib/screens/`: one file per screen. `payment_screen.dart` also holds
  `completeLocalDemoOrder` and `showDemoOrderSuccessDialog`, the single order
  confirmation used by every checkout path.
- `lib/providers/`: `CartProvider`, `CatalogProvider`, `BranchProvider`,
  `LoyaltyProvider`, `LanguageProvider` (package `provider`).
- `lib/data/`: Supabase config and `AdminRepository` (demo and live).
- `lib/l10n/app_localizations.dart`: all text. Write `context.l10n.text('English text')`
  and add the Arabic translation to the `_arabic` map in the same change.
- `lib/theme/`: `AppColors` and `AppTheme`, plus `AppSpacing` for spacing,
  radius and the 720 px max content width.
- `lib/widgets/section_header.dart`: `SectionHeader` and `StatusMessage`
  (use for every empty, error and "nothing found" state).
- `lib/utils/form_validators.dart`: shared form checks, including Saudi mobile
  numbers. `saudi_formatters.dart` formats SAR amounts and dates.
- `supabase/`: database schema and policies.
- `lib/printing/`: kitchen tickets for a WiFi (network) ESC/POS thermal
  printer. `KitchenTicket` holds the ticket text, `renderKitchenTicket` draws
  it as a black and white picture (so Arabic prints on any printer),
  `escPosForRaster` turns it into printer commands and
  `printer_transport_io.dart` sends them to port 9100. Settings and printed
  order ids live on the device (`SharedPreferences`), not in Supabase.
  `lib/widgets/kitchen_printer_panel.dart` has Admin > Printer, the Print
  ticket button in Orders and the automatic printing timer. The web build
  can't print (browsers can't open raw network connections).
- Dine-in: checkout offers **Dine-in** when the branch's `dine_in_enabled`
  switch (Admin > Tables) is on and it has active tables
  (`AdminRepository.dineInTables`). The customer picks a table on
  `TableMap`; the table's id and number go in `delivery_details`, and
  `place_order` checks the table and saves `table_id` and `table_number`.
- `lib/screens/my_orders_screen.dart`: the customer's orders (route
  `/my-orders`, also opened from Profile and the order confirmation). Shows
  each step with its time from `orders.status_history`, checks again every
  15 seconds while open, and has Order again (`lib/utils/reorder.dart`, today's
  prices, skips dishes or options that are gone, leaves out free offer items).
- `lib/models/branch_hours.dart`: ordering hours per branch (`branches.weekly_hours`,
  Saudi time, UTC+3) and `orders_paused`. Checkout shows `BranchClosedNotice`
  and the database trigger `orders_reject_when_closed` refuses the order too.
  Use `appNow()` from `lib/utils/app_clock.dart` for the time so tests can set it.
- `lib/widgets/admin_dashboard_tab.dart` and `lib/reports/sales_report.dart`:
  Admin > Dashboard (admins only, next to Orders). Figures are worked out on
  the phone from the orders the admin can read. `ReportQuery` turns into a
  plain map, so a later "ask in plain words" feature can produce queries.
  Demo mode shows made up sample figures until a demo order exists.
- `lib/l10n/operations_arabic.dart`: Arabic for the features above. `text()`
  looks there when the main `_arabic` map has no entry.
- `.maestro/sparita_qa_flow.yaml`: end to end UI flow for Maestro.

## Conventions

- Use theme colors and `AppSpacing`; avoid new hard coded colors and sizes.
- Every screen must work in Arabic (right to left) and at 360 px wide with
  large text. Wrap long values in `Flexible` or `Expanded` in rows.
- Keep the app usable in demo mode. Demo screens must say that nothing is sent
  to the restaurant and no payment is taken.
- Add or update a widget test in `test/` for any flow you change. Find widgets
  by their localized text (`AppLocalizations`) rather than hard coded English
  when the test runs in Arabic.
- In `setState`, never return a Future: use a block body
  (`setState(() { _future = load(); });`).
- Newer Flutter versions mark `package:flutter/material.dart` as deprecated.
  Keep using it, and do not run `dart fix --apply` for that migration, because
  it rewrites imports to `material_ui` and breaks older Flutter versions.
- After `flutter pub get`, do not commit unrelated changes to `pubspec.lock` or
  the generated plugin files under `linux/`, `macos/` and `windows/`.

## Skills already in this repo

`.agents/skills/` holds skills for Dart and Supabase work. When a task matches
one, read its `SKILL.md` first. The most useful here:
`dart-add-unit-test`, `dart-fix-runtime-errors`, `dart-run-static-analysis`,
`dart-resolve-package-conflicts`, `supabase` and
`supabase-postgres-best-practices`.
