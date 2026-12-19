import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/customer_orders_service.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/branch_hours.dart';
import 'package:restaurant_ordering_app/models/customer_order.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/models/restaurant_branch.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/catalog_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/reports/sales_report.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/screens/my_orders_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/utils/app_clock.dart';
import 'package:restaurant_ordering_app/utils/reorder.dart';
import 'package:restaurant_ordering_app/widgets/branch_hours_dialog.dart';

/// Live order status, ordering hours, reorder and the admin dashboard.

const _evening = DayHours(
  open: TimeOfDayMinutes.hm(14, 0),
  close: TimeOfDayMinutes.hm(3, 0),
);

/// Monday 21 December 2026 at [hour]:[minute] in Saudi Arabia.
DateTime _monday(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 21, hour, minute).subtract(saudiUtcOffset);

Widget _app(
  Widget home, {
  CartProvider? cart,
  BranchProvider? branches,
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<CartProvider>.value(value: cart ?? CartProvider()),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider<BranchProvider>.value(
      value: branches ?? BranchProvider(),
    ),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ChangeNotifierProvider(create: (_) => RestaurantInfoProvider()),
    ChangeNotifierProvider(create: (_) => CatalogProvider()),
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
    routes: {
      '/cart': (_) => const Scaffold(body: Text('Cart page')),
      '/my-orders': (_) => const MyOrdersScreen(),
    },
  ),
);

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _FakeOrders implements CustomerOrdersService {
  _FakeOrders(this.orders);

  List<CustomerOrder> orders;
  int calls = 0;

  @override
  bool get isDemo => false;

  @override
  Future<List<CustomerOrder>> myOrders() async {
    calls++;
    return orders;
  }
}

CustomerOrder _order({
  String status = 'preparing',
  String type = 'Delivery',
  List<CustomerOrderLine>? lines,
}) => CustomerOrder(
  id: 'o1',
  orderNumber: 'SP-1234ABCD',
  status: status,
  fulfillmentType: type,
  createdAt: _monday(19),
  total: 54,
  history: [
    OrderStatusEvent('pending', _monday(19)),
    OrderStatusEvent('confirmed', _monday(19, 2)),
    OrderStatusEvent('preparing', _monday(19, 5)),
  ],
  lines:
      lines ??
      const [
        CustomerOrderLine(
          menuItemId: 'item_2',
          name: 'Margherita',
          quantity: 2,
          unitPrice: 20,
        ),
        CustomerOrderLine(
          menuItemId: 'item_3',
          name: 'Pepsi (free offer)',
          quantity: 1,
          unitPrice: 0,
        ),
      ],
);

ReportOrder _reportOrder(
  DateTime placed, {
  String status = 'completed',
  String type = 'Delivery',
  String branch = 'al_nuqra',
  double total = 100,
  List<ReportItem> items = const [],
}) => ReportOrder(
  id: '${placed.millisecondsSinceEpoch}$status$type',
  createdAt: placed,
  status: status,
  fulfillmentType: type,
  branchId: branch,
  paymentMethod: 'Cash',
  total: total,
  items: items,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AdminRepository.resetDemoRatings();
  });
  tearDown(() => debugAppClock = DateTime.now);

  group('ordering hours', () {
    final hours = WeeklyHours({
      for (final key in weekdayKeys)
        if (key != 'fri') key: _evening,
      'sat': const DayHours(
        open: TimeOfDayMinutes.hm(10, 0),
        close: TimeOfDayMinutes.hm(10, 0),
      ),
    });

    test('evening hours run past midnight, Friday is closed', () {
      expect(hours.isOpenAt(_monday(10)), isFalse);
      expect(hours.isOpenAt(_monday(14)), isTrue);
      expect(hours.isOpenAt(_monday(23, 59)), isTrue);
      // Tuesday 2:30 AM still belongs to Monday night.
      expect(hours.isOpenAt(_monday(26, 30)), isTrue);
      expect(hours.isOpenAt(_monday(27)), isFalse);
      // Friday 21:00 closed, but Friday 1:00 AM is Thursday night.
      expect(hours.isOpenAt(_monday(4 * 24 + 21)), isFalse);
      expect(hours.isOpenAt(_monday(4 * 24 + 1)), isTrue);
      // Saturday: the same opening and closing time means all day.
      expect(hours.isOpenAt(_monday(5 * 24 + 8)), isTrue);
    });

    test('says when a closed branch opens again', () {
      final now = _monday(10);
      final opening = hours.nextOpening(now)!;
      expect(nextOpeningLabel(opening, now, arabic: false), 'today at 2:00 PM');
      expect(
        nextOpeningLabel(opening, now, arabic: true),
        'اليوم الساعة ٢:٠٠ م',
      );
      // Friday afternoon: Saturday opens at 10.
      final friday = _monday(4 * 24 + 15);
      expect(
        nextOpeningLabel(hours.nextOpening(friday)!, friday, arabic: false),
        'tomorrow at 10:00 AM',
      );
    });

    test('hours save and load as the database expects', () {
      final json = hours.toJson();
      expect(json['fri'], isNull);
      expect(json['mon'], {'open': '14:00', 'close': '03:00'});
      final loaded = WeeklyHours.fromJson(json)!;
      expect(loaded['fri'], isNull);
      expect(loaded['mon']!.close, const TimeOfDayMinutes.hm(3, 0));
      expect(WeeklyHours.fromJson(null), isNull);
    });

    test('a paused branch takes no orders; no hours means any time', () {
      final branch = restaurantBranches.first;
      expect(branch.isTakingOrdersAt(_monday(10)), isTrue);
      final paused = branch.withOrderingHours(
        weeklyHours: null,
        ordersPaused: true,
      );
      expect(paused.isTakingOrdersAt(_monday(20)), isFalse);
      expect(paused.nextOpeningAfter(_monday(20)), isNull);
    });

    test('a refused order explains that the branch is closed', () {
      expect(
        orderErrorMessage(
          const PostgrestException(
            message:
                'Branch closed: this branch is not taking orders right now',
          ),
        ),
        'This branch is not taking orders right now. Please choose another branch.',
      );
    });

    testWidgets('checkout stops a closed branch and says when it opens', (
      tester,
    ) async {
      debugAppClock = () => _monday(10);
      final branches = BranchProvider()
        ..replaceBranch(
          restaurantBranches.first.withOrderingHours(
            weeklyHours: WeeklyHours.everyDay(_evening),
            ordersPaused: false,
          ),
        );
      final cart = CartProvider()..addItem(FoodItemModel.mockPopular().first);
      await tester.pumpWidget(
        _app(const CheckoutScreen(), cart: cart, branches: branches),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('branch-closed-notice')),
      );
      expect(find.text('This branch is closed right now'), findsOneWidget);
      expect(find.text('Orders open today at 2:00 PM.'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Place Order'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        ),
      );
      expect(button.onPressed, isNull);

      // At 3 PM the branch is open again.
      debugAppClock = () => _monday(15);
      branches.replaceBranch(branches.branches.first);
      await tester.pumpAndSettle();
      expect(find.text('This branch is closed right now'), findsNothing);
    });

    testWidgets('the owner sets hours and pauses orders in the dialog', (
      tester,
    ) async {
      _view(tester, const Size(500, 1400));
      BranchHoursChoice? choice;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  choice = await BranchHoursDialog.show(
                    context,
                    branchName: 'Al-Nuqra',
                    weeklyHours: null,
                    ordersPaused: false,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('pause-orders-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('use-hours-switch')));
      await tester.pumpAndSettle();
      expect(find.text('Sunday'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('day-open-fri')));
      await tester.tap(find.byKey(const ValueKey('day-open-fri')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(choice, isNotNull);
      expect(choice!.ordersPaused, isTrue);
      final update = choice!.toUpdate();
      expect(update['orders_paused'], isTrue);
      final saved = update['weekly_hours'] as Map<String, Object?>;
      expect(saved['fri'], isNull);
      expect(saved['sun'], {'open': '14:00', 'close': '03:00'});
    });
  });

  group('order status and reorder', () {
    test('reads connected and demo order lines', () {
      final live = CustomerOrderLine.fromMap({
        'menu_item_id': 'item_2',
        'item_name_snapshot': 'Margherita',
        'quantity': 2,
        'unit_price_sar': 26,
        'selected_options': [
          {'choice_id': 'c1', 'label_en': 'Large'},
        ],
      });
      expect(live.optionChoiceIds, ['c1']);
      expect(live.optionsText, 'Large');
      final demo = CustomerOrderLine.fromMap({
        'menu_item_id': 'item_2',
        'item_name_snapshot': 'Margherita',
        'quantity': 1,
        'unit_price_sar': 24,
        'selected_options': 'Large',
        'option_choice_ids': ['c1'],
      });
      expect(demo.optionChoiceIds, ['c1']);
    });

    test('delivery orders get an Out for delivery step', () {
      expect(_order().steps, contains('out_for_delivery'));
      expect(
        _order(type: 'Car Pickup').steps,
        isNot(contains('out_for_delivery')),
      );
      expect(_order().currentStep, 2);
      expect(_order().reachedAt('confirmed'), _monday(19, 2));
      expect(
        orderStatusHint('ready', 'Dine-in'),
        'Your order is ready and is on its way to your table.',
      );
    });

    test('order again uses today\'s prices and skips what changed', () {
      final cart = CartProvider();
      final menu = FoodItemModel.mockPopular();
      final order = _order(
        lines: const [
          CustomerOrderLine(
            menuItemId: 'item_2',
            name: 'Margherita',
            quantity: 2,
            unitPrice: 20,
            instructions: 'Well done',
          ),
          CustomerOrderLine(
            menuItemId: 'gone',
            name: 'Old special',
            quantity: 1,
            unitPrice: 30,
          ),
          CustomerOrderLine(
            menuItemId: 'salad_caesar',
            name: 'Caesar',
            quantity: 1,
            unitPrice: 15,
            optionChoiceIds: ['removed-option'],
          ),
          CustomerOrderLine(
            menuItemId: 'item_3',
            name: 'Pepsi (free offer)',
            quantity: 1,
            unitPrice: 0,
          ),
        ],
      );
      final result = reorderInto(cart, menu, order);

      expect(result.addedCount, 2);
      expect(result.skipped, ['Old special', 'Caesar']);
      expect(cart.items, hasLength(1));
      expect(cart.items.single.quantity, 2);
      expect(cart.items.single.specialInstructions, 'Well done');
      final todayPrice = menu.singleWhere((item) => item.id == 'item_2').price;
      expect(cart.subtotal, todayPrice * 2);
    });

    testWidgets('customers follow the status and order again', (tester) async {
      final service = _FakeOrders([_order()]);
      final cart = CartProvider();
      await tester.pumpWidget(
        _app(
          MyOrdersScreen(
            service: service,
            refreshEvery: const Duration(seconds: 1),
          ),
          cart: cart,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('The kitchen is preparing your order.'), findsOneWidget);
      expect(find.text('Out for delivery'), findsOneWidget);
      expect(find.text('7:05 PM'), findsOneWidget);

      // Staff move it on; the screen checks again by itself.
      service.orders = [_order(status: 'out_for_delivery')];
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Your order is on the way.'), findsOneWidget);

      await tester.tap(find.text('Order again'));
      await tester.pumpAndSettle();
      expect(find.text('Cart page'), findsOneWidget);
      expect(cart.itemCount, 2, reason: 'the free Pepsi is not added again');
    });

    testWidgets('a cancelled order shows why, with no steps', (tester) async {
      await tester.pumpWidget(
        _app(
          MyOrdersScreen(service: _FakeOrders([_order(status: 'cancelled')])),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Past orders'), findsOneWidget);
      expect(
        find.text(
          'This order was cancelled. Contact the branch if you have questions.',
        ),
        findsOneWidget,
      );
      expect(find.text('Preparing'), findsNothing);
    });

    testWidgets('demo: a status set in Admin shows on My orders', (
      tester,
    ) async {
      final repository = AdminRepository.demo();
      await repository.saveDemoOrder(
        order: {
          'id': 'demo_o1',
          'order_number': 'DEMO-1',
          'status': 'pending',
          'fulfillment_type': 'Personal Pickup',
          'created_at': DateTime.now().toIso8601String(),
          'total_sar': 24.0,
        },
        items: [
          {
            'menu_item_id': 'item_2',
            'item_name_snapshot': 'Margherita',
            'quantity': 1,
            'unit_price_sar': 24.0,
            'selected_options': '',
            'option_choice_ids': <String>[],
          },
        ],
      );
      await repository.setOrderStatus('demo_o1', 'ready');

      final orders = await const DemoCustomerOrdersService().myOrders();
      expect(orders.single.status, 'ready');
      expect(orders.single.history.map((event) => event.status), [
        'pending',
        'ready',
      ]);

      await tester.pumpWidget(_app(const MyOrdersScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Your order is ready to collect.'), findsOneWidget);
      expect(find.textContaining('Demo: these orders stay'), findsOneWidget);
    });

    testWidgets('My orders fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _app(
          MyOrdersScreen(service: _FakeOrders([_order()])),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('طلباتي'), findsOneWidget);
      expect(find.text('المطبخ يحضّر طلبك الآن.'), findsOneWidget);
      expect(find.text('اطلب مرة أخرى'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('reports', () {
    final now = _monday(21);
    final orders = [
      _reportOrder(
        _monday(13),
        total: 50,
        items: const [
          ReportItem(
            menuItemId: 'item_2',
            name: 'Margherita',
            quantity: 2,
            lineTotal: 48,
          ),
        ],
      ),
      _reportOrder(
        _monday(20),
        type: 'Car Pickup',
        branch: 'al_suwaifla',
        total: 30,
        items: const [
          ReportItem(
            menuItemId: 'item_3',
            name: 'Pasta',
            quantity: 1,
            lineTotal: 27,
          ),
          ReportItem(
            menuItemId: 'pepsi',
            name: 'Pepsi (free offer)',
            quantity: 1,
            lineTotal: 0,
          ),
        ],
      ),
      _reportOrder(_monday(20, 30), status: 'cancelled', total: 999),
      // Sunday night 11:30 PM Saudi time is still Sunday.
      _reportOrder(_monday(-1, 30), total: 40),
    ];

    test('days follow Saudi time and cancelled orders are not sales', () {
      final result = runReport(
        orders,
        ReportQuery(from: saudiDate(2026, 12, 20), to: saudiDate(2026, 12, 21)),
      );
      expect(result.orders, 3);
      expect(result.cancelled, 1);
      expect(result.sales, 120);
      expect(result.dishes, 3, reason: 'free offer items are not counted');
      expect(result.rows.map((row) => row.key), ['2026-12-20', '2026-12-21']);
      expect(result.rows.last.sales, 80);
      expect(result.rows.last.cancelled, 1);
    });

    test('filters by branch and order type, and groups by dish', () {
      final day = saudiDate(2026, 12, 21);
      final branch = runReport(
        orders,
        ReportQuery(from: day, to: day, branchId: 'al_suwaifla'),
      );
      expect(branch.sales, 30);
      final dishes = runReport(
        orders,
        ReportQuery(from: day, to: day, groupBy: ReportGrouping.dish),
      );
      expect(dishes.rows.first.key, 'item_2');
      expect(dishes.rows.first.dishes, 2);
      expect(dishes.rows.map((row) => row.key), isNot(contains('pepsi')));
      final types = runReport(
        orders,
        ReportQuery(from: day, to: day, orderType: 'Car Pickup'),
      );
      expect(types.orders, 1);
    });

    test('a report query can be saved and read back', () {
      final query = ReportQuery(
        from: saudiDate(2026, 12, 1),
        to: saudiDate(2026, 12, 21),
        branchId: 'al_nuqra',
        groupBy: ReportGrouping.weekday,
      );
      final copy = ReportQuery.fromMap(query.toMap());
      expect(copy.toMap(), query.toMap());
      expect(query.toMap()['from'], '2026-12-01');
    });

    test('copies as a table with commas quoted', () {
      final result = runReport(
        orders,
        ReportQuery(
          from: saudiDate(2026, 12, 21),
          to: saudiDate(2026, 12, 21),
          groupBy: ReportGrouping.orderType,
        ),
      );
      final csv = reportToCsv(
        result,
        label: (row) => row.key == 'Delivery' ? 'Delivery, home' : row.key,
        headers: const [
          'Type',
          'Orders',
          'Sales',
          'Average',
          'Dishes',
          'Cancelled',
        ],
      );
      final lines = csv.split('\n');
      expect(lines.first, 'Type,Orders,Sales,Average,Dishes,Cancelled');
      expect(lines[1], '"Delivery, home",1,50.00,50.00,2,1');
    });

    test('the dashboard summary covers today, best sellers and busy hours', () {
      final summary = summarizeDashboard(orders, now);
      expect(summary.todaySales, 80);
      expect(summary.todayOrders, 2);
      expect(summary.yesterdaySales, 40);
      // Sunday's order was at 11:30 PM, after 9 PM.
      expect(summary.yesterdaySoFarSales, 0);
      expect(summary.topDishes.first.key, 'item_2');
      expect(summary.busyHours[20], 1);
      expect(summary.busyHours[13], 1);
      expect(summary.busiestHour, 13);
    });

    test('demo sample orders are the same each time', () {
      final dishes = [(id: 'item_2', name: 'Margherita', price: 24.0)];
      final first = sampleReportOrders(now, dishes: dishes, branchIds: ['a']);
      final second = sampleReportOrders(now, dishes: dishes, branchIds: ['a']);
      expect(first, isNotEmpty);
      expect(first.length, second.length);
      expect(first.every((order) => !order.createdAt.isAfter(now)), isTrue);
    });

    Future<void> openDashboard(WidgetTester tester, String label) async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('demo dashboard shows sample figures and copies a report', (
      tester,
    ) async {
      _view(tester, const Size(800, 1600));
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(_app(const AdminScreen()));
      await openDashboard(tester, 'Dashboard');

      expect(
        find.textContaining('Sample figures for the demo'),
        findsOneWidget,
      );
      expect(find.text('Sales today'), findsOneWidget);
      expect(find.text('Best sellers, last 7 days'), findsOneWidget);

      await tester.dragUntilVisible(
        find.byKey(const ValueKey('report-copy')),
        find.byKey(const ValueKey('admin-dashboard')),
        const Offset(0, -300),
      );
      await tester.ensureVisible(find.byKey(const ValueKey('report-copy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('report-copy')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Report copied'), findsOneWidget);
      expect(copied, startsWith('Day,Orders,Sales (SAR)'));
    });

    testWidgets('a real demo order replaces the sample figures', (
      tester,
    ) async {
      _view(tester, const Size(800, 1600));
      await AdminRepository.demo().saveDemoOrder(
        order: {
          'id': 'demo_today',
          'order_number': 'DEMO-2',
          'status': 'pending',
          'fulfillment_type': 'Delivery',
          'branch_id': 'al_nuqra',
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'total_sar': 66.0,
        },
        items: const [],
      );
      await tester.pumpWidget(_app(const AdminScreen()));
      await openDashboard(tester, 'Dashboard');

      expect(find.textContaining('Sample figures'), findsNothing);
      final tile = find.byKey(const ValueKey('tile-today-sales'));
      expect(
        find.descendant(of: tile, matching: find.text('SAR 66.00')),
        findsOneWidget,
      );
    });

    testWidgets('dashboard fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _app(
          const AdminScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await openDashboard(tester, 'لوحة المتابعة');
      expect(find.text('مبيعات اليوم'), findsOneWidget);
      await tester.drag(
        find.byKey(const ValueKey('admin-dashboard')),
        const Offset(0, -2500),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
