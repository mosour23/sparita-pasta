import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/reservation_service.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/reservation.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';

/// Stands in for the database so connected reservations can be tested.
class _FakeReservationService implements ReservationService {
  _FakeReservationService({this.error});

  final ReservationSubmissionException? error;
  final List<Reservation> received = [];

  @override
  Future<String> createReservation(Reservation reservation) async {
    received.add(reservation);
    if (error != null) throw error!;
    return 'RS-1A2B3C4D';
  }
}

Widget _app({Locale locale = const Locale('en', 'SA'), double textScale = 1}) =>
    ChangeNotifierProvider(
      create: (_) => BranchProvider(),
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const ReservationScreen(),
      ),
    );

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _fillAndConfirm(
  WidgetTester tester, {
  AppLocalizations l10n = const AppLocalizations(Locale('en', 'SA')),
}) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(
    _field(l10n.text('Full name')),
    250,
    scrollable: scrollable,
  );
  await tester.enterText(_field(l10n.text('Full name')), 'Sara Ahmed');
  await tester.enterText(_field(l10n.text('Contact phone')), '0551234567');
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.tap(find.text(l10n.text('Confirm Reservation')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => SupabaseConfig.debugReservationServiceOverride = null);

  test('buildCreateReservationParams matches create_reservation', () {
    final params = buildCreateReservationParams(
      Reservation(
        id: 'local',
        date: DateTime(2026, 3, 5),
        time: '20:30',
        guests: 4,
        isFamilySection: true,
        customerName: 'Sara Ahmed',
        customerPhone: '0551234567',
        branchId: 'al_suwaifla',
      ),
    );
    expect(params, {
      'p_branch_id': 'al_suwaifla',
      'p_customer_name': 'Sara Ahmed',
      'p_customer_phone': '0551234567',
      'p_reservation_date': '2026-03-05',
      'p_reservation_time': '20:30',
      'p_guests': 4,
      'p_is_family_section': true,
      'p_notes': '',
    });
  });

  test('reservation errors are plain and translated', () {
    const arabic = AppLocalizations(Locale('ar'));
    final messages = {
      for (final detail in [
        'Reservation time has already passed',
        'You already have 3 upcoming reservations',
        'Branch not available',
        'Guests must be between 1 and 12',
      ])
        detail: reservationErrorMessage(PostgrestException(message: detail)),
    };
    expect(
      messages['You already have 3 upcoming reservations'],
      contains('contact the restaurant'),
    );
    expect(messages['Branch not available'], contains('choose another branch'));
    expect(
      reservationErrorMessage(Exception('offline')),
      connectionProblemMessage,
    );
    for (final message in messages.values) {
      expect(arabic.text(message), isNot(message), reason: message);
    }
  });

  testWidgets('connected reservation is sent to the restaurant', (
    tester,
  ) async {
    _setViewport(tester, const Size(952, 845));
    final service = _FakeReservationService();
    SupabaseConfig.debugReservationServiceOverride = service;
    final demoBefore = (await AdminRepository.demo().reservations()).length;

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Your request is sent to the restaurant, which will contact you to confirm it.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Add one guest'));
    await tester.pumpAndSettle();
    await _fillAndConfirm(tester);

    final sent = service.received.single;
    expect(sent.customerName, 'Sara Ahmed');
    expect(sent.customerPhone, '0551234567');
    expect(sent.branchId, 'al_nuqra');
    expect(sent.guests, 3);
    expect(sent.time, '19:00');

    expect(find.text('Reservation request sent'), findsOneWidget);
    expect(find.text('Reservation number'), findsOneWidget);
    expect(find.text('RS-1A2B3C4D'), findsOneWidget);
    expect(
      find.text('The restaurant will contact you to confirm your reservation.'),
      findsOneWidget,
    );
    expect(
      (await AdminRepository.demo().reservations()).length,
      demoBefore,
      reason: 'a real reservation must not also be saved as a demo one',
    );
  });

  testWidgets('a refused reservation explains why and keeps the form', (
    tester,
  ) async {
    _setViewport(tester, const Size(952, 845));
    SupabaseConfig.debugReservationServiceOverride = _FakeReservationService(
      error: ReservationSubmissionException(
        reservationErrorMessage(
          const PostgrestException(message: 'Branch not available'),
        ),
      ),
    );

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await _fillAndConfirm(tester);

    expect(find.text('Reservation request sent'), findsNothing);
    expect(
      find.text(
        'This branch is not taking reservations right now. Please choose another branch.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sara Ahmed'), findsOneWidget);
    expect(find.text('Confirm Reservation'), findsOneWidget);
  });

  testWidgets(
    'connected reservation works in Arabic at 360 px with large text',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      SupabaseConfig.debugReservationServiceOverride =
          _FakeReservationService();
      const l10n = AppLocalizations(Locale('ar', 'SA'));

      await tester.pumpWidget(
        _app(locale: const Locale('ar', 'SA'), textScale: 1.8),
      );
      await tester.pumpAndSettle();
      expect(
        Directionality.of(tester.element(find.byType(ReservationScreen))),
        TextDirection.rtl,
      );
      expect(find.text(l10n.text('Your details')), findsOneWidget);

      await _fillAndConfirm(tester, l10n: l10n);

      expect(find.text(l10n.text('Reservation request sent')), findsOneWidget);
      expect(find.text('RS-1A2B3C4D'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'demo reservation also fits in Arabic at 360 px with large text',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      const l10n = AppLocalizations(Locale('ar', 'SA'));

      await tester.pumpWidget(
        _app(locale: const Locale('ar', 'SA'), textScale: 1.8),
      );
      await tester.pumpAndSettle();
      await _fillAndConfirm(tester, l10n: l10n);

      expect(find.text(l10n.text('Reservation saved')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
