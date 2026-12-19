# restaurant_ordering_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Kitchen printer

Admin > Printer connects the restaurant tablet or phone to a WiFi or network
(LAN) thermal receipt printer that supports ESC/POS, usually on port 9100.
Tickets print as a picture, so Arabic works on any such printer.

1. Connect the printer to the restaurant WiFi (or the router by cable) and
   give it a fixed IP address on the router.
2. Find its IP address on its self-test page (hold the feed button while
   switching it on, on most models).
3. On the restaurant tablet, open Admin > Printer, enter the IP address,
   choose the paper width and ticket language, and tap Print test ticket.
4. Switch on Print new orders automatically if every order should print by
   itself while Admin is open on that tablet. Otherwise staff tap Print
   ticket on an order in Admin > Orders. A second print says REPRINT.

Printing works from the Android, iPhone and desktop apps, not the web build.
No Supabase change is needed.

