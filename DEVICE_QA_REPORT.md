# Sparita App QA Report

**Date:** 2026-12-02  
**Build tested:** `codex/report-code-alignment` at `8f9b5f8` (Android debug build)  
**Device:** Samsung Galaxy S23 Ultra (`SM-S916B`), Android 17, 1080 × 2340 px (about 384 × 832 dp)  
**Backend state:** Demo mode; Supabase is not configured in this build.

## Overall condition

The app is usable as a visual demo. Core menu, cart, checkout, payment demo, confirmation, reservation, profile, and Admin paths rendered and completed on the phone. The checkout and payment forms fit the tested device, and all 30 widget tests passed.

It is **not ready for production use**. A populated cart makes the Home tab blank, several Arabic screens still show English copy, optional extras have no confirmed prices, and this build stores demo orders and reservations only for the current app session. Real orders are not sent and payments are not processed.

## Findings

### P0 — Home becomes blank while the cart has items

After adding an item, selecting Home leaves only a full-screen “View Cart” control. The Home content and tab bar disappear behind it. This reproduced in English and Arabic and clears after checkout empties the cart.

**Root cause:** the tab shell embeds `HomeScreen(showBottomNavigationBar: false)`, but [home_screen.dart](lib/screens/home_screen.dart) still returns `_ViewCartBar` from its `bottomNavigationBar` when `cart.itemCount > 0` (around lines 263–273). In the shell’s `IndexedStack`, that child footer expands to the full tab body.

Captures: [English](artifacts/device-qa/english/home-cart-visible.png), [Arabic](artifacts/device-qa/arabic/home-cart-visible.png).

### P1 — Arabic coverage is incomplete

- The Reserve form and its confirmation dialog remain in English in Arabic mode. The strings are hard-coded in [reservation_screen.dart](lib/screens/reservation_screen.dart) (for example, `Reserve a Table`, `Date and time`, and `Confirm Reservation`).
- Search uses English title, hint, and “Popular Items” copy in [search_screen.dart](lib/screens/search_screen.dart).
- The Admin “Reservations” tab label remains English in [admin_screen.dart](lib/screens/admin_screen.dart), although the rest of that dashboard is mostly localized.
- Arabic Home keeps English section titles such as “Chef’s Picks” and English dish names/descriptions. In the Arabic Search cards, long names such as Shanghai Chicken and Pepperoni Pizza are ellipsized at the tested width.

Arabic tab direction, category labels, Profile, Checkout, Cart, and the order confirmation otherwise displayed RTL layouts and Arabic copy. Back arrows point in the RTL direction.

### P1 — Optional extra prices are unresolved

Dish details label Extra cheese, Extra chicken, and Extra shrimp as “Price TBD.” Selecting Extra cheese did not change the displayed SAR 15.00 item price or cart total. The UI does warn that these are demo options, but the menu needs confirmed prices before it can take real orders.

### P2 — Checkout errors stay visible after typing

Submitting empty fields correctly blocks the order and marks required fields. After typing, the red required messages/borders can remain until the next submit attempt. The empty-submit path also does not move focus to the first invalid field, so users must scroll to find errors. Re-submitting after completing required fields succeeded.

### Demo-only limitation — no production order/payment persistence

The Admin dashboard explicitly identifies demo data as temporary. Test orders and reservations appeared in Admin during the same app session, but the app says they are not sent to the restaurant. The payment screen warns that it does not process a real charge. Outbound Call, WhatsApp, and Directions actions were not exercised.

## What worked well

- Search found Caesar Salad; dish details opened and showed optional extras.
- Cart quantity controls, item notes, order notes, and totals worked. Item price and selected options appeared as separate cart details.
- Checkout’s loyalty banner and sticky total/action bar fit on the device. Empty-submit validation worked. Valid `DEMO10` discount and invalid-code feedback both appeared correctly.
- Cash checkout and the online demo card path both reached confirmation. Confirmation kept the demo reference on one line and showed customer name, phone, branch, and address.
- Payment validation rejected empty card fields. Dummy test card data completed the demo flow; no real card data was used.
- Reservation date/time pickers, guest count, family-section choice, and save flow worked. The reservation appeared under Admin for the session.
- Profile showed both branches and the daily 2:00 PM–3:00 AM opening hours.
- Home’s bottom scroll reached its final card without cutting it off. Category labels were readable in the Arabic Home screenshot.

## Verification

- **Widget tests:** 30 passed, 0 failed.
- **Flutter analyze:** no warning or error diagnostics; 70 info-level lints remain (mostly `const`, deprecated API, and brace-style suggestions). The command returned a nonzero status because of those info diagnostics. The `.bat` launcher could not start under this Windows environment, so the bundled Flutter tool snapshot was used directly.
- **Manual device coverage:** English first, then Arabic, at the phone’s 384 × 832 dp viewport. The repository tests also exercise narrow 360 px layouts, category chips, and Home scroll padding.
- **Limits:** no Supabase-backed account/order flow, real payment processing, outbound phone/messaging/maps links, or separate integration-test suite was exercised.

## Screenshot index

The screen-by-screen captures are grouped in [SCREENSHOT_INDEX.md](artifacts/device-qa/SCREENSHOT_INDEX.md). The payment details screenshots show only entry/validation states in the curated index; test card values are intentionally omitted.
