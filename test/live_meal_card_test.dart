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
import 'package:restaurant_ordering_app/widgets/offers_card.dart';

/// Stands in for the meal stamps in the database.
class _FakeLoyaltyService implements LoyaltyService {
  _FakeLoyaltyService(this.stamps);

  int stamps;
  int calls = 0;
  bool fail = false;

  @override
  Future<int> fetchMealStamps() async {
    calls++;
    if (fail) throw Exception('offline');
    return stamps;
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
      discount: 15,
      total: 0,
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

  group('meal card in connected mode', () {
    test('reads the real stamps; there are no sample stamps', () async {
      final service = _FakeLoyaltyService(4);
      final loyalty = LoyaltyProvider(service: service);
      expect(loyalty.isLive, isTrue);
      expect(loyalty.mealStamps, 0);

      await loyalty.refresh();
      expect(loyalty.mealStamps, 4);
      expect(loyalty.canUseFreeMealStamp, isFalse);
      loyalty.dispose();
    });

    test(
      'after an order the used stamps are gone and are read again',
      () async {
        final service = _FakeLoyaltyService(6);
        final loyalty = LoyaltyProvider(service: service);
        await loyalty.refresh();
        loyalty.redeemFreeMealStamp();

        service.stamps = 0; // the database used 6 stamps
        loyalty.orderPlaced();
        expect(loyalty.mealStamps, 0);
        expect(loyalty.hasRedeemedReward, isFalse);
        await pumpEventQueue();
        expect(service.calls, 2);
        expect(loyalty.mealStamps, 0);
        loyalty.dispose();
      },
    );

    test('drops a free meal the stamps no longer cover', () async {
      final service = _FakeLoyaltyService(6);
      final loyalty = LoyaltyProvider(service: service);
      await loyalty.refresh();
      loyalty.redeemFreeMealStamp();

      service.stamps = 2; // used on another phone
      await loyalty.refresh();
      expect(loyalty.hasRedeemedReward, isFalse);
      expect(loyalty.mealStamps, 2);
      loyalty.dispose();
    });

    test('keeps the last stamps when they cannot be read', () async {
      final service = _FakeLoyaltyService(3);
      final loyalty = LoyaltyProvider(service: service);
      await loyalty.refresh();

      service.fail = true;
      await loyalty.refresh();
      expect(loyalty.mealStamps, 3);
      expect(loyalty.loadError, isNotNull);
      loyalty.dispose();
    });
  });

  test('a refused free meal has a plain, translated message', () {
    for (final detail in [
      'Not enough meal stamps',
      'Not enough loyalty points',
      'Invalid reward',
    ]) {
      final message = orderErrorMessage(PostgrestException(message: detail));
      expect(message, contains('meal card has changed'), reason: detail);
    }
    final message = orderErrorMessage(
      const PostgrestException(message: 'Not enough meal stamps'),
    );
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

  Future<void> useFreeMealAndPlace(WidgetTester tester) async {
    final scrollable = find.byType(Scrollable).first;
    final useMeal = find.text('Use my free meal');
    await tester.scrollUntilVisible(useMeal, 250, scrollable: scrollable);
    await tester.tap(useMeal);
    await tester.pumpAndSettle();
    final placeOrder = find.textContaining('Place Order');
    await tester.scrollUntilVisible(placeOrder, 250, scrollable: scrollable);
    await tester.tap(placeOrder);
    await tester.pumpAndSettle();
  }

  testWidgets('connected checkout shows the meal card and sends the free '
      'meal', (tester) async {
    final loyaltyService = _FakeLoyaltyService(6);
    final orderService = _FakeOrderService(
      onPlace: () => loyaltyService.stamps = 0,
    );
    SupabaseConfig.debugLoyaltyServiceOverride = loyaltyService;
    SupabaseConfig.debugOrderServiceOverride = orderService;

    await openCheckout(tester);
    await tester.scrollUntilVisible(
      find.text('6 of 6 meals'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Offers'), findsOneWidget);
    expect(find.textContaining('Promo'), findsNothing);

    await useFreeMealAndPlace(tester);

    expect(orderService.received.single['p_reward_code'], 'stamp_free_meal');
    expect(find.text('SP-TEST1234'), findsOneWidget);

    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    final loyalty = Provider.of<LoyaltyProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    );
    expect(loyalty.mealStamps, 0);
    expect(loyalty.hasRedeemedReward, isFalse);
  });

  testWidgets('a refused free meal is explained and removed', (tester) async {
    final loyaltyService = _FakeLoyaltyService(6);
    SupabaseConfig.debugLoyaltyServiceOverride = loyaltyService;
    SupabaseConfig.debugOrderServiceOverride = _FakeOrderService(
      error: OrderSubmissionException(
        orderErrorMessage(
          const PostgrestException(message: 'Not enough meal stamps'),
        ),
      ),
    );

    await openCheckout(tester);
    loyaltyService.stamps = 1; // used on another phone meanwhile
    await useFreeMealAndPlace(tester);

    expect(
      find.text(
        'Your meal card has changed. Please check your free meal and try again.',
      ),
      findsOneWidget,
    );
    final loyalty = Provider.of<LoyaltyProvider>(
      tester.element(find.byType(HomeScreen, skipOffstage: false)),
      listen: false,
    );
    expect(loyalty.hasRedeemedReward, isFalse);
    expect(loyalty.mealStamps, 1);
  });

  for (final live in [true, false]) {
    testWidgets(
      '${live ? 'connected' : 'demo'} Home offers card fits in Arabic at '
      '360 px with large text',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final loyalty = live
            ? LoyaltyProvider(service: _FakeLoyaltyService(2))
            : LoyaltyProvider();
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
                  child: OffersCard(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(l10n.text('DEMO')),
          live ? findsNothing : findsOneWidget,
        );
        expect(
          find.text(l10n.mealStampsProgress(live ? 2 : 5, 6)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);
