import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reservation form saves selections to local admin state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(952, 845);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en', 'SA'),
        supportedLocales: const [Locale('en', 'SA')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: const ReservationScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reservation Details'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(find.text('Number of Guests'), findsOneWidget);
    expect(find.text('Family Section (Privacy)'), findsOneWidget);
    expect(find.text('Confirm Reservation'), findsOneWidget);

    final dateAndTimeButtons = find.widgetWithText(TextButton, 'Change');
    expect(dateAndTimeButtons, findsNWidgets(2));

    await tester.tap(dateAndTimeButtons.first);
    await tester.pumpAndSettle();
    expect(find.text('SELECT RESERVATION DATE'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(dateAndTimeButtons.last);
    await tester.pumpAndSettle();
    expect(find.text('SELECT RESERVATION TIME'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add one guest'));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Family Section (Privacy)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Reservation'));
    await tester.pumpAndSettle();

    expect(find.text('Reservation saved'), findsOneWidget);
    expect(find.textContaining('Number of Guests: 3'), findsOneWidget);
    expect(
      find.textContaining('Family Section (Privacy): Requested'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Saved to Admin > Reservations'),
      findsOneWidget,
    );

    final reservations = await AdminRepository.demo().reservations();
    expect(reservations, isNotEmpty);
    expect(reservations.first.guests, 3);
    expect(reservations.first.isFamilySection, isTrue);
    expect(reservations.first.status, 'Pending');
  });
}
