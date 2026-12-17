import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/loyalty_service.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/widgets/loyalty_points_card.dart';

/// Stands in for the database's points balance.
class _FakeLoyaltyService implements LoyaltyService {
  _FakeLoyaltyService(this.balance);

  int balance;
  int calls = 0;
  bool fail = false;

  @override
  Future<int> fetchPoints() async {
    calls++;
    if (fail) throw Exception('offline');
    return balance;
  }

  @override
  Future<int> fetchMealStamps() async {
    if (fail) throw Exception('offline');
    return 0;
  }
}

class _FakeOrderService implements OrderService {
  _FakeOrderService({this.onPlace, this.error});

  final void Function()? onPlace;
  final OrderSubmissionException? error;
  final List<Map<String, dynamic>> received = [];

  @override
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params) async {
    received.add(params);
    if (error != null) throw error!;
    onPlace?.call();
    return const PlacedOrder(
      id: 'order-uuid',
      orderNumber: 'SP-TEST1234',
      subtotal: 15,
      discount: 10,
      total: 5,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  tearDown(() {
    SupabaseConfig.debugLoyaltyServiceOverride = null;
    SupabaseConfig.debugOrderServiceOverride = null;
  });

  group('LoyaltyProvider in demo mode', () {
    test('keeps the 320 sample points and spends them at once', () {
      final loyalty = LoyaltyProvider();
      expect(loyalty.isLive, isFalse);
      expect(loyalty.points, 320);

      expect(loyalty.redeemPoints(), isTrue);
      expect(loyalty.points, 220);
      expect(loyalty.rewardCode, 'points_100');

      loyalty.clearRedeemedReward();
      expect(loyalty.points, 220, reason: 'demo points stay spent');
    });

    test('a reward never takes more than the order costs', () {
      final loyalty = LoyaltyProvider()..redeemFreeDelivery();
      expect(loyalty.discountForSubtotal(1), 1);
      expect(loyalty.discountForSubtotal(40), 5);
    });
  });

  group('LoyaltyProvider in connected mode', () {
    test('reads the real balance and only holds points for a reward', () async {
      final service = _FakeLoyaltyService(200);
      final loyalty = LoyaltyProvider(service: service);
      expect(loyalty.isLive, isTrue);
      expect(loyalty.points, 0, reason: 'no sample points');

      await loyalty.refresh();
      expect(loyalty.points, 200);

      expect(loyalty.redeemFreeMeal(), isFalse, reason: 'needs 500');
      expect(loyalty.redeemFreeDelivery(), isTrue);
      expect(loyalty.points, 50);
      expect(loyalty.rewardCode, 'free_delivery');

      loyalty.clearRedeemedReward();
      expect(loyalty.points, 200, reason: 'held points are released');
      loyalty.dispose();
    });

    test('after an order the spent points are gone and the balance is read '
        'again', () async {
      final service = _FakeLoyaltyService(200);
      final loyalty = LoyaltyProvider(service: service);
      await loyalty.refresh();
      loyalty.redeemPoints();

      service.balance = 100; // the database spent 100 points
      loyalty.orderPlaced();
      expect(loyalty.points, 100);
      expect(loyalty.hasRedeemedReward, isFalse);
      await pumpEventQueue();
      expect(service.calls, 2);
      expect(loyalty.points, 100);
      loyalty.dispose();
    });

    test('drops a reward the new balance no longer covers', () async {
      final service = _FakeLoyaltyService(200);
      final loyalty = LoyaltyProvider(service: service);
      await loyalty.refresh();
      loyalty.redeemFreeDelivery();

      service.balance = 120;
      await loyalty.refresh();
      expect(loyalty.hasRedeemedReward, isFalse);
      expect(loyalty.points, 120);
      loyalty.dispose();
    });

    test('keeps the last balance when it cannot be read', () async {
      final service = _FakeLoyaltyService(200);
      final loyalty = LoyaltyProvider(service: service);
      await loyalty.refresh();

      service.fail = true;
      await loyalty.refresh();
      expect(loyalty.points, 200);
      expect(loyalty.loadError, isNotNull);
      loyalty.dispose();
    });
  });

  test('a refused reward has a plain, translated message', () {
    final message = orderErrorMessage(
      const PostgrestException(message: 'Not enough loyalty points'),
    );
    expect(message, contains('points balance has changed'));
    const arabic = AppLocalizations(Locale('ar'));
    expect(arabic.text(message), isNot(message));
  });

  Future<void> openCheckout(WidgetTester tester) async {
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();
    Provider.of<CartProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    ).addItem(FoodItemModel.mockPopular().first);
    await tester.pump();
    Navigator.of(
      tester.element(find.byType(HomeScreen)),
    ).pushNamed('/checkout');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Personal Pickup'));
    await tester.tap(find.text('Personal Pickup'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Full name'), 'Live Customer');
    await tester.enterText(_field('Contact phone'), '0551234567');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
  }

  Future<void> redeemAndPlace(WidgetTester tester) async {
    final scrollable = find.byType(Scrollable).first;
    final redeem = find.text('Redeem 100 points for SAR 10 off');
    await tester.scrollUntilVisible(redeem, 250, scrollable: scrollable);
    await tester.tap(redeem);
    await tester.pumpAndSettle();
    final placeOrder = find.textContaining('Place Order');
    await tester.scrollUntilVisible(placeOrder, 250, scrollable: scrollable);
    await tester.tap(placeOrder);
    await tester.pumpAndSettle();
  }

  testWidgets('connected checkout shows real points and sends the reward', (
    tester,
  ) async {
    final loyaltyService = _FakeLoyaltyService(230);
    final orderService = _FakeOrderService(
      onPlace: () => loyaltyService.balance = 130,
    );
    SupabaseConfig.debugLoyaltyServiceOverride = loyaltyService;
    SupabaseConfig.debugOrderServiceOverride = orderService;

    await openCheckout(tester);
    await tester.scrollUntilVisible(
      find.text('Your Rewards'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Your Rewards'), findsOneWidget);
    expect(find.text('230 points'), findsOneWidget);
    expect(find.text('DEMO'), findsNothing);
    expect(
      find.text('Earn 1 point for every SAR 10 once your order is completed.'),
      findsOneWidget,
    );
    expect(find.textContaining('Promo'), findsNothing);

    await redeemAndPlace(tester);

    expect(orderService.received.single['p_reward_code'], 'points_100');
    expect(find.text('SP-TEST1234'), findsOneWidget);

    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    final loyalty = Provider.of<LoyaltyProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    );
    expect(loyalty.points, 130);
    expect(loyalty.hasRedeemedReward, isFalse);
  });

  testWidgets('a refused reward is explained and removed', (tester) async {
    final loyaltyService = _FakeLoyaltyService(150);
    SupabaseConfig.debugLoyaltyServiceOverride = loyaltyService;
    SupabaseConfig.debugOrderServiceOverride = _FakeOrderService(
      error: OrderSubmissionException(
        orderErrorMessage(
          const PostgrestException(message: 'Not enough loyalty points'),
        ),
      ),
    );

    await openCheckout(tester);
    loyaltyService.balance = 40; // spent on another phone meanwhile
    await redeemAndPlace(tester);

    expect(
      find.text(
        'Your points balance has changed. Please check your reward and try again.',
      ),
      findsOneWidget,
    );
    final loyalty = Provider.of<LoyaltyProvider>(
      tester.element(find.byType(HomeScreen, skipOffstage: false)),
      listen: false,
    );
    expect(loyalty.hasRedeemedReward, isFalse);
    expect(loyalty.points, 40);
  });

  testWidgets('home rewards card fits in Arabic at 360 px with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final loyalty = LoyaltyProvider(service: _FakeLoyaltyService(180));
    await loyalty.refresh();
    const l10n = AppLocalizations(Locale('ar', 'SA'));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: loyalty,
        child: MaterialApp(
          locale: const Locale('ar', 'SA'),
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
            ).copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: LoyaltyPointsCard(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        l10n.text(
          'Earn 1 point for every SAR 10 once your order is completed.',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.text('DEMO')), findsNothing);
    expect(find.text('180'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'demo home rewards card fits in Arabic at 360 px with large text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final loyalty = LoyaltyProvider();
      const l10n = AppLocalizations(Locale('ar', 'SA'));

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: loyalty,
          child: MaterialApp(
            locale: const Locale('ar', 'SA'),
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
              ).copyWith(textScaler: const TextScaler.linear(1.8)),
              child: child!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: LoyaltyPointsCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.text('DEMO')), findsOneWidget);
      expect(find.text('320'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);
