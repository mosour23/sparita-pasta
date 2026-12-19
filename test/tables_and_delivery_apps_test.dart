import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/reservation_service.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/delivery_app_link.dart';
import 'package:restaurant_ordering_app/models/reservation.dart';
import 'package:restaurant_ordering_app/models/restaurant_info.dart';
import 'package:restaurant_ordering_app/models/restaurant_table.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/widgets/delivery_apps_section.dart';

/// Covers the rest of the owner's September notes: a table map for
/// bookings, and links to the restaurant's delivery app pages.
Widget _screen(
  Widget home, {
  RestaurantInfoProvider? info,
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider(create: (_) => BranchProvider()),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ChangeNotifierProvider<RestaurantInfoProvider>.value(
      value: info ?? RestaurantInfoProvider(),
    ),
  ],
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
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: page!,
    ),
    home: home,
  ),
);

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _table(int number) => find.bySemanticsLabel(RegExp('^Table $number · '));

Future<void> _openMap(
  WidgetTester tester, {
  String label = 'Pick on the map',
}) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _fillDetails(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Full name'),
    'Sara Ahmed',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Contact phone'),
    '0551234567',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    AdminRepository.resetDemoTables();
    AdminRepository.resetDemoRestaurantInfo();
  });

  group('table rules', () {
    const four = RestaurantTable(
      id: 't4',
      branchId: 'al_nuqra',
      number: 4,
      seats: 4,
      row: 0,
      column: 0,
    );

    test('a table fits the party and the family section', () {
      expect(
        four.fits(guests: 4, familySection: false, branchHasFamilyTables: true),
        isTrue,
      );
      expect(
        four.fits(guests: 5, familySection: false, branchHasFamilyTables: true),
        isFalse,
        reason: 'too small',
      );
      expect(
        four.fits(guests: 2, familySection: true, branchHasFamilyTables: true),
        isFalse,
        reason: 'not in the family section',
      );
      expect(
        four.fits(guests: 2, familySection: true, branchHasFamilyTables: false),
        isTrue,
        reason: 'no family tables to choose from',
      );
    });

    test('a booking holds its table for 2 hours either side', () {
      final seven = DateTime(2027, 1, 5, 19);
      expect(bookingsOverlap(seven, DateTime(2027, 1, 5, 20, 59)), isTrue);
      expect(bookingsOverlap(seven, DateTime(2027, 1, 5, 21)), isFalse);
      expect(bookingsOverlap(seven, DateTime(2027, 1, 5, 17, 1)), isTrue);
    });

    test('the table goes to the database only when one was picked', () {
      final base = Reservation(
        id: 'r1',
        date: DateTime(2027, 1, 5),
        time: '19:00',
        guests: 2,
        isFamilySection: false,
        branchId: 'al_nuqra',
      );
      expect(
        buildCreateReservationParams(base).containsKey('p_table_id'),
        isFalse,
      );
      final withTable = Reservation(
        id: 'r1',
        date: DateTime(2027, 1, 5),
        time: '19:00',
        guests: 2,
        isFamilySection: false,
        branchId: 'al_nuqra',
        tableId: 'uuid-5',
        tableNumber: 5,
      );
      expect(buildCreateReservationParams(withTable)['p_table_id'], 'uuid-5');
    });

    test('table errors from the database are plain', () {
      expect(
        reservationErrorMessage(
          const PostgrestException(message: 'Table already booked'),
        ),
        'That table was just booked for this time. Please choose another table.',
      );
      expect(
        reservationErrorMessage(
          const PostgrestException(message: 'Table too small'),
        ),
        'That table is too small for your party. Please choose a bigger table.',
      );
    });

    test('a booking from the database brings its table number', () {
      final reservation = Reservation.fromMap({
        'id': 'r1',
        'reservation_date': '2027-01-05',
        'reservation_time': '19:00:00',
        'guests': 2,
        'table_id': 'uuid-5',
        'restaurant_tables': {'table_number': 5},
      });
      expect(reservation.tableId, 'uuid-5');
      expect(reservation.tableNumber, 5);
      expect(reservation.dateTime, DateTime(2027, 1, 5, 19));
    });
  });

  group('table map when booking', () {
    testWidgets('the customer picks a free table and it is then booked', (
      tester,
    ) async {
      _view(tester, const Size(800, 2000));
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_screen(const ReservationScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Your table'), findsOneWidget);
      expect(
        find.text('The restaurant will choose a table for you.'),
        findsOneWidget,
      );
      await _openMap(tester);
      expect(_table(5), findsOneWidget);
      expect(find.text('Tap a free table to choose it.'), findsOneWidget);

      await tester.tap(_table(5));
      await tester.pumpAndSettle();
      expect(find.text('Table 5 · 6 seats'), findsOneWidget);

      await _fillDetails(tester);
      await tester.tap(find.text('Confirm Reservation'));
      await tester.pumpAndSettle();
      expect(find.text('Reservation saved'), findsOneWidget);
      expect(find.text('Table 5'), findsOneWidget);

      final saved = Reservation.fromMap(
        (await AdminRepository.demo().reservations()).first,
      );
      expect(saved.tableId, 'al_nuqra_table_5');
      expect(saved.tableNumber, 5);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      // Someone else booking the same time now sees table 5 as booked.
      expect(find.bySemanticsLabel(RegExp(r'^Table 5 .*Booked$')), findsOne);
      await tester.tap(_table(5));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This table is booked at that time. Please choose another one.',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('small tables and the family section are respected', (
      tester,
    ) async {
      _view(tester, const Size(800, 2000));
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_screen(const ReservationScreen()));
      await tester.pumpAndSettle();
      await _openMap(tester);

      await tester.tap(_table(4)); // 4 seats, 2 guests
      await tester.pumpAndSettle();
      expect(find.text('Table 4 · 4 seats'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Add one guest'));
        await tester.pumpAndSettle();
      }
      expect(
        find.text(
          'Your table no longer fits this booking, so it was cleared. Please pick another one.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tap a free table to choose it.'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^Table 4 .*Not suitable$')),
        findsOne,
      );
      await tester.tap(_table(1));
      await tester.pumpAndSettle();
      expect(
        find.text('This table has 2 seats. Please choose a bigger one.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Family Section (Privacy)'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'^Table 5 .*Not suitable$')),
        findsOne,
        reason: 'only family tables when the family section is asked for',
      );
      expect(find.bySemanticsLabel(RegExp(r'^Table 8 .*Available$')), findsOne);
      expect(
        find.text('Family section tables show the family icon.'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('the table map fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _screen(
          const ReservationScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.8,
        ),
      );
      await tester.pumpAndSettle();
      await _openMap(tester, label: 'اختر من الخريطة');
      await tester.ensureVisible(find.text('اضغط على طاولة متاحة لاختيارها.'));
      await tester.pumpAndSettle();
      expect(find.text('متاحة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('admin tables', () {
    testWidgets('the owner adds a table and switches one off', (tester) async {
      _view(tester, const Size(800, 2400));
      await tester.pumpWidget(_screen(const AdminScreen()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tables'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tables'));
      await tester.pumpAndSettle();

      expect(find.text('Table 9'), findsOneWidget);
      await tester.tap(find.text('Add a table'));
      await tester.pumpAndSettle();
      TextEditingController field(String label) =>
          (find.widgetWithText(TextFormField, label).evaluate().single.widget
                  as TextFormField)
              .controller!;
      expect(field('Table number').text, '10');

      // Row 1, column 1 already has table 1.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Row on the map'),
        '1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Column on the map'),
        '1',
      );
      await tester.tap(find.text('Save table'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Another table is in that place. Choose another row or column.',
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Column on the map'),
        '2',
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Seats'), '20');
      await tester.tap(find.text('Save table'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number from 1 to 12.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Seats'), '2');
      await tester.tap(find.text('Save table'));
      await tester.pumpAndSettle();
      expect(find.text('Table 10'), findsOneWidget);

      // Switch table 3 off: customers no longer see it.
      await tester.tap(find.byTooltip('Edit').at(2));
      await tester.pumpAndSettle();
      expect(find.text('Edit table 3'), findsOneWidget);
      await tester.tap(find.text('Shown to customers').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save table'));
      await tester.pumpAndSettle();

      final customerTables = await AdminRepository.demo().tables('al_nuqra');
      expect(customerTables.map((t) => t.number), contains(10));
      expect(customerTables.map((t) => t.number), isNot(contains(3)));
      final tenth = customerTables.singleWhere((t) => t.number == 10);
      expect((tenth.row, tenth.column, tenth.seats), (0, 1, 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('admin Tables tab fits at 360 px in Arabic', (tester) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _screen(
          const AdminScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('الطاولات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الطاولات'));
      await tester.pumpAndSettle();

      final intro = find.textContaining('رتّب طاولات الصالة');
      expect(intro, findsOneWidget);
      final list = tester.widget<Scrollable>(
        find.ancestor(of: intro, matching: find.byType(Scrollable)).first,
      );
      await tester.scrollUntilVisible(
        find.text('طاولة 9'),
        200,
        scrollable: find.byWidget(list),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('delivery apps', () {
    test('only named apps with full links are kept, and only on ones show', () {
      final apps = DeliveryAppLink.listFrom([
        {'name': 'Jahez', 'url': 'https://jahez.net/sparita', 'enabled': true},
        {'name': 'Off app', 'url': 'https://example.com', 'enabled': false},
        {'name': '', 'url': 'https://example.com'},
        'not an app',
        {'name': 'No https', 'url': 'http://example.com'},
      ]);
      expect(apps.map((app) => app.name), ['Jahez', 'Off app', 'No https']);
      final info = RestaurantInfo(deliveryApps: apps);
      expect(info.visibleDeliveryApps.map((app) => app.name), ['Jahez']);
    });

    test('an older database without delivery apps is not asked for them', () {
      final older = RestaurantInfo.fromMap(const {'whatsapp_number': ''});
      expect(older.deliveryAppsSupported, isFalse);
      expect(older.toMap().containsKey('delivery_apps'), isFalse);
      expect(const RestaurantInfo().toMap()['delivery_apps'], isEmpty);
    });

    testWidgets('the owner adds a delivery app and Home shows it', (
      tester,
    ) async {
      _view(tester, const Size(800, 2400));
      final info = RestaurantInfoProvider();
      await tester.pumpWidget(_screen(const AdminScreen(), info: info));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Contact & VAT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contact & VAT'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add a delivery app'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'App name'),
        'Jahez',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Restaurant link in the app'),
        'jahez.net/sparita',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a full link that starts with https://'),
        findsOneWidget,
      );
      expect(info.info.deliveryApps, isEmpty, reason: 'not saved yet');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Restaurant link in the app'),
        'https://jahez.net/sparita',
      );
      // A second app, switched off.
      await tester.tap(find.text('Add a delivery app'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'App name').last,
        'HungerStation',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Restaurant link in the app').last,
        'https://hungerstation.com/sparita',
      );
      await tester.tap(find.text('Shown on Home').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(info.info.deliveryApps.map((app) => app.name), [
        'Jahez',
        'HungerStation',
      ]);
      expect(info.info.visibleDeliveryApps.map((app) => app.name), ['Jahez']);

      await tester.pumpWidget(
        _screen(
          const Scaffold(
            body: SingleChildScrollView(child: DeliveryAppsSection()),
          ),
          info: info,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Also on delivery apps'), findsOneWidget);
      expect(find.text('Order on Jahez'), findsOneWidget);
      expect(find.text('Order on HungerStation'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no apps, no section', (tester) async {
      await tester.pumpWidget(
        _screen(const Scaffold(body: DeliveryAppsSection())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Also on delivery apps'), findsNothing);
    });

    testWidgets(
      'delivery app buttons fit in Arabic at 360 px with large text',
      (tester) async {
        _view(tester, const Size(360, 800));
        final info = RestaurantInfoProvider();
        await AdminRepository.demo().saveRestaurantInfo(
          const RestaurantInfo(
            deliveryApps: [
              DeliveryAppLink(name: 'جاهز', url: 'https://jahez.net/sparita'),
              DeliveryAppLink(
                name: 'هنقرستيشن',
                url: 'https://hungerstation.com/sparita',
              ),
            ],
          ),
        );
        await info.load();
        await tester.pumpWidget(
          _screen(
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: DeliveryAppsSection(),
              ),
            ),
            info: info,
            locale: const Locale('ar', 'SA'),
            textScale: 1.8,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('متوفرون أيضًا في تطبيقات التوصيل'), findsOneWidget);
        expect(find.text('اطلب عبر جاهز'), findsOneWidget);
        expect(find.text('اطلب عبر هنقرستيشن'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
