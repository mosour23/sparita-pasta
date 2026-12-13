import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/reservation.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';

Widget _app({Locale locale = const Locale('en', 'SA')}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  theme: AppTheme.light,
  home: const ReservationScreen(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reservation form saves selections to local admin state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(952, 845);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Date and time'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(find.text('Number of guests'), findsOneWidget);
    expect(find.text('Family Section (Privacy)'), findsOneWidget);
    expect(find.text('Confirm Reservation'), findsOneWidget);

    await tester.tap(find.text('Time'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a reservation time'), findsOneWidget);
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
    expect(find.textContaining('3 guests'), findsOneWidget);
    expect(find.textContaining('Family Section'), findsWidgets);

    final saved = Reservation.fromMap(
      (await AdminRepository.demo().reservations()).first,
    );
    expect(saved.guests, 3);
    expect(saved.isFamilySection, isTrue);
    expect(saved.status, 'pending');
    expect(saved.time, '19:00');
  });

  testWidgets('guest count stays between 1 and 12', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final remove = find.byTooltip('Remove one guest');
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(of: remove, matching: find.byType(IconButton)),
          )
          .onPressed,
      isNull,
    );

    for (var i = 0; i < 15; i++) {
      final add = find.byTooltip('Add one guest');
      final button = tester.widget<IconButton>(
        find.ancestor(of: add, matching: find.byType(IconButton)),
      );
      if (button.onPressed == null) break;
      await tester.tap(add);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('reservation screen is translated in Arabic', (tester) async {
    await tester.pumpWidget(_app(locale: const Locale('ar', 'SA')));
    await tester.pumpAndSettle();
    const l10n = AppLocalizations(Locale('ar', 'SA'));

    expect(find.text(l10n.text('Reserve a Table')), findsOneWidget);
    expect(find.text(l10n.text('Confirm Reservation')), findsOneWidget);
    expect(find.text('Confirm Reservation'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Reservation round-trips through a map', () {
    final reservation = Reservation(
      id: 'r1',
      date: DateTime(2026, 12, 24),
      time: '20:30',
      guests: 4,
      isFamilySection: true,
    );
    final copy = Reservation.fromMap(reservation.toMap());
    expect(copy.id, 'r1');
    expect(copy.date, DateTime(2026, 12, 24));
    expect(copy.time, '20:30');
    expect(copy.guests, 4);
    expect(copy.isFamilySection, isTrue);
    expect(copy.status, 'pending');
  });
}
