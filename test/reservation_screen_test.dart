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

    expect(find.text('Reserve a Table'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(find.text('Number of guests'), findsOneWidget);
    expect(find.text('Family Section (Privacy)'), findsOneWidget);
    expect(find.text('Confirm Reservation'), findsOneWidget);

    await tester.tap(find.text('Date').first);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Time').first);
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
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
    expect(
      find.text(
        'This demo reservation is available in Admin > Reservations for this session.',
      ),
      findsOneWidget,
    );

    final reservations = await AdminRepository.demo().reservations();
    expect(reservations, isNotEmpty);
    expect(reservations.first['guests'], 3);
    expect(reservations.first['is_family_section'], isTrue);
    expect(reservations.first['status'], 'pending');
  });

  testWidgets('reservation form and confirmation are localized in Arabic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const locale = Locale('ar', 'SA');
    final l10n = AppLocalizations(locale);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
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

    expect(find.text(l10n.text('Reserve a Table')), findsOneWidget);
    expect(find.text(l10n.text('Date and time')), findsOneWidget);
    expect(find.text(l10n.text('Number of guests')), findsOneWidget);
    expect(find.text(l10n.text('Family Section (Privacy)')), findsOneWidget);
    expect(find.text(l10n.text('Confirm Reservation')), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ReservationScreen))),
      TextDirection.rtl,
    );

    await tester.tap(find.text(l10n.text('Confirm Reservation')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.text('Reservation saved')), findsOneWidget);
    expect(
      find.text(
        l10n.text(
          'This demo reservation is available in Admin > Reservations for this session.',
        ),
      ),
      findsOneWidget,
    );
  });
}
