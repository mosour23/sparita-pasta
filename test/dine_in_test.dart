import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/printing/kitchen_ticket.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/catalog_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';

/// Dine-in: customers in the restaurant order to their table and pay there.
Widget _screen(
  Widget home, {
  CartProvider? cart,
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<CartProvider>.value(value: cart ?? CartProvider()),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider(create: (_) => BranchProvider()),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ChangeNotifierProvider(create: (_) => CatalogProvider()),
    ChangeNotifierProvider(create: (_) => RestaurantInfoProvider()),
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

CartProvider _cartWithOneDish() =>
    CartProvider()..addItem(FoodItemModel.mockPopular().first);

Finder _table(int number) => find.bySemanticsLabel(RegExp('^Table $number · '));

Finder _textField(String label) => find.widgetWithText(TextFormField, label);

/// Stands in for the database so the connected checkout can be tested.
class _FakeOrderService implements OrderService {
  final List<Map<String, dynamic>> received = [];

  @override
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params) async {
    received.add(params);
    return const PlacedOrder(
      id: 'order-uuid',
      orderNumber: 'SP-DINE1234',
      subtotal: 15,
      discount: 0,
      total: 15,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AdminRepository.resetDemoTables();
    AdminRepository.resetDemoRestaurantInfo();
  });

  group('repository', () {
    test(
      'demo branches take dine-in until the owner switches it off',
      () async {
        final repository = AdminRepository.demo();
        expect(await repository.dineInEnabled('al_nuqra'), isTrue);
        expect(await repository.dineInTables('al_nuqra'), isNotEmpty);

        await repository.setDineInEnabled('al_nuqra', false);
        expect(await repository.dineInEnabled('al_nuqra'), isFalse);
        expect(await repository.dineInTables('al_nuqra'), isEmpty);
        expect(await repository.dineInEnabled('al_suwaifla'), isTrue);
      },
    );
  });

  group('order to the database', () {
    test('the table id goes with the order and no prices are sent', () {
      final params = buildPlaceOrderParams(
        branchId: 'al_nuqra',
        fulfillmentType: 'Dine-in',
        customerName: 'Ali',
        customerPhone: '0551234567',
        items: [CartItem(item: FoodItemModel.mockPopular().first)],
        paymentMethod: 'Cash',
        deliveryDetails: const {
          'method': 'Dine-in',
          'table_id': 'table-uuid',
          'table_number': '5',
        },
      );
      expect(params['p_fulfillment_type'], 'Dine-in');
      expect(params['p_delivery_address'], isNull);
      expect((params['p_delivery_details'] as Map)['table_id'], 'table-uuid');
      expect(params.toString(), isNot(contains('price')));
    });

    test('dine-in refusals are explained, in English and Arabic', () {
      final dineInOff = orderErrorMessage(
        const PostgrestException(message: 'Dine-in not available'),
      );
      final tableOff = orderErrorMessage(
        const PostgrestException(message: 'Table not available'),
      );
      expect(dineInOff, dineInUnavailableMessage);
      expect(tableOff, tableUnavailableMessage);
      const arabic = AppLocalizations(Locale('ar'));
      expect(arabic.text(dineInOff), isNot(dineInOff));
      expect(arabic.text(tableOff), isNot(tableOff));
    });
  });

  group('kitchen ticket', () {
    test('a dine-in order prints its table in the banner', () {
      final ticket = KitchenTicket.fromOrder(
        {
          'order_number': 'SP-1',
          'fulfillment_type': 'Dine-in',
          'delivery_details': {'method': 'Dine-in', 'table_number': '5'},
          'customer_name': 'Ali',
          'created_at': '2026-12-19T12:00:00Z',
        },
        const [],
        arabic: false,
      );
      expect(ticket.orderTypeBanner, 'TABLE 5');
      expect(ticket.address, isEmpty);
    });
  });

  group('checkout', () {
    testWidgets('a customer orders to table 3 and pays at the table', (
      tester,
    ) async {
      _view(tester, const Size(800, 2600));
      final cart = _cartWithOneDish();
      await tester.pumpWidget(_screen(const CheckoutScreen(), cart: cart));
      await tester.pumpAndSettle();

      expect(find.text('How would you like your order?'), findsOneWidget);
      await tester.tap(find.text('Dine-in'));
      await tester.pumpAndSettle();

      // No address fields and no delivery fee for dine-in.
      expect(find.text('Street and building'), findsNothing);
      expect(find.text('Delivery fee'), findsNothing);
      expect(
        find.text('Pay at your table when your food arrives'),
        findsOneWidget,
      );
      expect(find.text('Card at your table'), findsOneWidget);

      await tester.enterText(_textField('Full name'), 'Table Guest');
      await tester.enterText(_textField('Contact phone'), '0501234567');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();

      // The order can't go without a table.
      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();
      expect(find.text('Please choose your table.'), findsOneWidget);
      expect(find.text('Order confirmed'), findsNothing);

      await tester.ensureVisible(_table(3));
      await tester.tap(_table(3));
      await tester.pumpAndSettle();
      expect(find.text('Table 3 · 4 seats'), findsOneWidget);
      expect(find.text('Please choose your table.'), findsNothing);

      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Table 3'), findsWidgets);

      final saved = (await AdminRepository.demo().orders()).first;
      expect(saved['fulfillment_type'], 'Dine-in');
      expect(saved['table_number'], 3);
      expect(saved['delivery_address'], isNull);
      expect(saved['delivery_fee_sar'], 0);
      final details = saved['delivery_details'] as Map;
      expect(details['table_number'], '3');
      expect(details['table_id'], 'al_nuqra_table_3');
      expect(tester.takeException(), isNull);
    });

    testWidgets('connected checkout sends the table to the restaurant', (
      tester,
    ) async {
      final service = _FakeOrderService();
      SupabaseConfig.debugOrderServiceOverride = service;
      addTearDown(() => SupabaseConfig.debugOrderServiceOverride = null);
      _view(tester, const Size(800, 2600));
      await tester.pumpWidget(
        _screen(const CheckoutScreen(), cart: _cartWithOneDish()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dine-in'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your order is sent to the kitchen'),
        findsOneWidget,
      );
      await tester.enterText(_textField('Full name'), 'Table Guest');
      await tester.enterText(_textField('Contact phone'), '0501234567');
      tester.testTextInput.hide();
      await tester.ensureVisible(_table(5));
      await tester.tap(_table(5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();

      final params = service.received.single;
      expect(params['p_fulfillment_type'], 'Dine-in');
      expect(params['p_delivery_address'], isNull);
      expect(params['p_delivery_details'], {
        'method': 'Dine-in',
        'table_id': 'al_nuqra_table_5',
        'table_number': '5',
      });
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(
        find.text('Your order was sent to the kitchen. Pay at your table.'),
        findsOneWidget,
      );
      expect(find.text('Table 5'), findsWidgets);
    });

    testWidgets('no Dine-in choice when the owner switches it off', (
      tester,
    ) async {
      await AdminRepository.demo().setDineInEnabled('al_nuqra', false);
      _view(tester, const Size(800, 2000));
      await tester.pumpWidget(
        _screen(const CheckoutScreen(), cart: _cartWithOneDish()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dine-in'), findsNothing);
      expect(find.text('Delivery or Pickup'), findsOneWidget);
    });

    testWidgets('no Dine-in choice when the branch has no tables on', (
      tester,
    ) async {
      final repository = AdminRepository.demo();
      for (final table in await repository.tables('al_nuqra')) {
        await repository.deleteTable(table.id);
      }
      _view(tester, const Size(800, 2000));
      await tester.pumpWidget(
        _screen(const CheckoutScreen(), cart: _cartWithOneDish()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dine-in'), findsNothing);
    });

    testWidgets('the table map fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _screen(
          const CheckoutScreen(),
          cart: _cartWithOneDish(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.8,
        ),
      );
      await tester.pumpAndSettle();
      final dineIn = find.text('داخل المطعم');
      await tester.ensureVisible(dineIn);
      await tester.pumpAndSettle();
      await tester.tap(dineIn);
      await tester.pumpAndSettle();
      final hint = find.text(
        'اضغط على الطاولة التي تجلس عليها. رقمها مكتوب على الطاولة.',
      );
      await tester.ensureVisible(hint);
      await tester.pumpAndSettle();
      expect(find.text('لم تختر طاولة بعد.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('admin', () {
    testWidgets('the owner switches dine-in off for a branch in Tables', (
      tester,
    ) async {
      _view(tester, const Size(800, 2400));
      await tester.pumpWidget(_screen(const AdminScreen()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tables'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tables'));
      await tester.pumpAndSettle();

      expect(find.text('Dine-in orders'), findsOneWidget);
      expect(find.textContaining('Customers pick their table'), findsOneWidget);
      await tester.tap(find.text('Dine-in orders'));
      await tester.pumpAndSettle();
      expect(await AdminRepository.demo().dineInEnabled('al_nuqra'), isFalse);
      expect(
        find.textContaining("Customers at this branch don't see Dine-in"),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dine-in order shows its table in Orders', (tester) async {
      await AdminRepository.demo().saveDemoOrder(
        order: {
          'id': 'demo_dine_in_1',
          'order_number': 'DEMO-DINE1',
          'status': 'pending',
          'fulfillment_type': 'Dine-in',
          'customer_name': 'Table Guest',
          'customer_phone': '0501234567',
          'delivery_details': {
            'method': 'Dine-in',
            'table_id': 'al_nuqra_table_5',
            'table_number': '5',
          },
          'table_number': 5,
          'created_at': DateTime.now().toIso8601String(),
          'total_sar': 20.0,
        },
        items: const [],
      );
      _view(tester, const Size(800, 2000));
      await tester.pumpWidget(_screen(const AdminScreen()));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Table Guest · Dine-in · Table 5'),
        findsOneWidget,
      );
      await tester.tap(find.text('DEMO-DINE1'));
      await tester.pumpAndSettle();
      expect(find.text('Dine-in details'), findsOneWidget);
      expect(find.textContaining('Table: 5'), findsOneWidget);
      expect(find.textContaining('al_nuqra_table_5'), findsNothing);
    });
  });
}
