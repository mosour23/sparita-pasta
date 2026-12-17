import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/loyalty_service.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/category_model.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/models/order_offers.dart';
import 'package:restaurant_ordering_app/models/restaurant_info.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/utils/saudi_formatters.dart';
import 'package:restaurant_ordering_app/widgets/flash_deals_section.dart';
import 'package:restaurant_ordering_app/widgets/offers_card.dart';

/// Covers the owner's September notes: Flash Deals, the boxes, the offers the
/// admin sets (which replaced points) and the meal card.
class _FakeLoyaltyService implements LoyaltyService {
  _FakeLoyaltyService({required this.stamps});

  int stamps;

  @override
  Future<int> fetchMealStamps() async => stamps;
}

FoodItemModel _item(String id) =>
    FoodItemModel.mockPopular().singleWhere((item) => item.id == id);

Widget _wrap(Widget child, {Locale locale = const Locale('en', 'SA')}) =>
    MaterialApp(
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
        ).copyWith(textScaler: const TextScaler.linear(1.8)),
        child: page!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

Widget _screen(
  Widget home, {
  RestaurantInfoProvider? info,
  CartProvider? cart,
  LoyaltyProvider? loyalty,
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1.8,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<CartProvider>.value(value: cart ?? CartProvider()),
    ChangeNotifierProvider<LoyaltyProvider>.value(
      value: loyalty ?? LoyaltyProvider(),
    ),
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

void _phone(WidgetTester tester, {double height = 800}) {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(AdminRepository.resetDemoRestaurantInfo);

  group('deals and boxes', () {
    test('a dish is a deal only when its old price is higher', () {
      final mystery = _item('box_mystery');
      expect(mystery.isDeal, isTrue);
      expect(mystery.dealPercentOff, 29);

      final family = _item('box_family');
      expect(family.isDeal, isFalse);
      expect(family.dealPercentOff, 0);

      expect(
        FoodItemModel.fromSupabase({
          'id': 'x',
          'name_en': 'X',
          'price_sar': 20,
          'original_price_sar': 18,
        }).isDeal,
        isFalse,
      );
    });

    test('both boxes are in the Boxes category', () {
      expect(
        CategoryModel.mock().map((category) => category.id),
        contains('cat_boxes'),
      );
      expect(_item('box_mystery').categoryId, 'cat_boxes');
      expect(_item('box_family').categoryId, 'cat_boxes');
    });

    testWidgets('Home shows Flash Deals with the Mystery Box', (tester) async {
      await tester.pumpWidget(const RestaurantApp());
      await tester.pumpAndSettle();

      expect(find.byType(FlashDealsSection), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FlashDealsSection),
          matching: find.text('Mystery Box'),
        ),
        findsOneWidget,
      );
      expect(find.text('29% OFF'), findsOneWidget);
    });

    testWidgets('Flash Deals fit in Arabic at 360 px with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LoyaltyProvider(),
          child: _wrap(
            FlashDealsSection(flashDeals: [_item('box_mystery')]),
            locale: const Locale('ar', 'SA'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('بوكس المفاجأة'), findsOneWidget);
      expect(find.text('خصم 29٪'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('offers set by the admin', () {
    test('the owner\'s starting offers', () {
      const offers = OrderOffers();
      expect(offers.deliveryFee, 0, reason: 'the admin sets the real fee');
      expect(offers.freeDeliveryMin, 200);
      expect(offers.hasFreeDeliveryOffer, isFalse, reason: 'no fee to waive');
      expect(offers.freeItems.map((offer) => offer.menuItemId), [
        'drink_pepsi',
        'salad_caesar',
      ]);
      expect(offers.mealCardEnabled, isTrue);
      expect(offers.mealCardMeals, 6);
    });

    test('delivery is free from the order total the admin set', () {
      const offers = OrderOffers(deliveryFee: 15, freeDeliveryMin: 200);
      expect(offers.deliveryFeeFor(120, delivery: true), 15);
      expect(offers.deliveryFeeFor(200, delivery: true), 0);
      expect(offers.deliveryFeeFor(120, delivery: false), 0);
      expect(offers.amountToFreeDelivery(120), 80);
      expect(offers.amountToFreeDelivery(250), 0);

      const noFreeDelivery = OrderOffers(
        deliveryFee: 15,
        freeDeliveryMin: null,
      );
      expect(noFreeDelivery.deliveryFeeFor(900, delivery: true), 15);
      expect(noFreeDelivery.amountToFreeDelivery(10), 0);
    });

    test('every free item the order reaches is added', () {
      const offers = OrderOffers();
      expect(offers.freeItemsFor(299), isEmpty);
      expect(offers.freeItemsFor(300).map((o) => o.menuItemId), [
        'drink_pepsi',
      ]);
      expect(offers.freeItemsFor(500).map((o) => o.menuItemId), [
        'drink_pepsi',
        'salad_caesar',
      ]);
    });

    test('offers survive a trip through the database row', () {
      const offers = OrderOffers(
        deliveryFee: 12.5,
        freeDeliveryMin: null,
        freeItems: [FreeItemOffer(menuItemId: 'drink_pepsi', minOrder: 150)],
        mealCardEnabled: false,
        mealCardMeals: 9,
      );
      final copy = OrderOffers.fromMap(offers.toMap());
      expect(copy.deliveryFee, 12.5);
      expect(copy.freeDeliveryMin, isNull);
      expect(copy.freeItems.single.minOrder, 150);
      expect(copy.mealCardEnabled, isFalse);
      expect(copy.mealCardMeals, 9);
    });

    test('a database without the offer settings shows no offers', () {
      final info = RestaurantInfo.fromMap({'whatsapp_number': '966500000000'});
      expect(info.offers.freeItems, isEmpty);
      expect(info.offers.freeDeliveryMin, isNull);
      expect(info.offers.mealCardEnabled, isFalse);
    });

    testWidgets('Home offers card fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _phone(tester, height: 1000);
      final info = RestaurantInfoProvider()
        ..updateOffers(const OrderOffers(deliveryFee: 15));
      const l10n = AppLocalizations(Locale('ar', 'SA'));
      String sar(double value) =>
          SaudiFormatters.formatSar(value, arabic: true);
      final pepsi = _item('drink_pepsi').localizedName(true);

      await tester.pumpWidget(
        _screen(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: OffersCard(),
            ),
          ),
          info: info,
          locale: const Locale('ar', 'SA'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.freeDeliveryFrom(sar(200))), findsOneWidget);
      expect(find.text(l10n.freeItemFrom(pepsi, sar(300))), findsOneWidget);
      expect(find.text(l10n.mealCardRule(6)), findsOneWidget);
      expect(find.text(l10n.text('DEMO')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no fee means no free delivery line on Home', (tester) async {
      await tester.pumpWidget(
        _screen(
          const Scaffold(body: SingleChildScrollView(child: OffersCard())),
          info: RestaurantInfoProvider()..updateOffers(const OrderOffers()),
          textScale: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Free delivery'), findsNothing);
      expect(find.text('Free Pepsi on orders from SAR 300.00'), findsOneWidget);
    });

    testWidgets('checkout adds the delivery fee below the free delivery total', (
      tester,
    ) async {
      _phone(tester, height: 900);
      final info = RestaurantInfoProvider()
        ..updateOffers(const OrderOffers(deliveryFee: 15));
      final item = FoodItemModel.mockPopular().first;

      await tester.pumpWidget(
        _screen(
          const CheckoutScreen(),
          info: info,
          cart: CartProvider()..addItem(item),
          textScale: 1,
        ),
      );
      await tester.pumpAndSettle();
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Delivery fee'),
        250,
        scrollable: scrollable,
      );

      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Delivery fee'),
                matching: find.byType(Row),
              )
              .first,
          matching: find.text('SAR 15.00'),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Add ${SaudiFormatters.formatSar(200 - item.price)} more for free delivery.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(SaudiFormatters.formatSar(item.price + 15)),
        findsWidgets,
        reason: 'the total includes the fee',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a big order gets free delivery and the free items', (
      tester,
    ) async {
      _phone(tester, height: 900);
      final info = RestaurantInfoProvider()
        ..updateOffers(const OrderOffers(deliveryFee: 15));
      final item = FoodItemModel.mockPopular().first;
      final cart = CartProvider()..addItem(item);
      cart.updateQuantity(cart.items.first.cartKey, (500 / item.price).ceil());

      await tester.pumpWidget(
        _screen(
          const CheckoutScreen(),
          info: info,
          cart: cart,
          locale: const Locale('ar', 'SA'),
        ),
      );
      await tester.pumpAndSettle();
      const l10n = AppLocalizations(Locale('ar', 'SA'));
      final scrollable = find.byType(Scrollable).first;
      final pepsi = _item('drink_pepsi').localizedName(true);
      final salad = _item('salad_caesar').localizedName(true);

      await tester.scrollUntilVisible(
        find.text(l10n.freeItemAdded(pepsi)),
        250,
        scrollable: scrollable,
      );
      expect(find.text(l10n.freeItemAdded(salad)), findsOneWidget);
      expect(find.text(l10n.text('Your delivery is free.')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l10n.freeItemLabel(salad)),
        250,
        scrollable: scrollable,
      );
      expect(find.text(l10n.freeItemLabel(pepsi)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the admin sets the offers customers see', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final info = RestaurantInfoProvider();

      await tester.pumpWidget(
        _screen(const AdminScreen(), info: info, textScale: 1),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Offers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offers'));
      await tester.pumpAndSettle();

      TextFormField field(String label) =>
          find.widgetWithText(TextFormField, label).evaluate().single.widget
              as TextFormField;
      expect(field('Delivery fee (SAR)').controller!.text, '0');
      expect(field('Free delivery from (SAR)').controller!.text, '200');
      expect(find.text('Pepsi'), findsOneWidget);
      expect(find.text('Caesar Salad'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Delivery fee (SAR)'),
        '12',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Free delivery from (SAR)'),
        '',
      );
      // Take off the salad (the second free item).
      await tester.tap(find.byTooltip('Remove').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Meals before the free one'),
        '1',
      );
      await tester.tap(find.text('Save offers'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number from 2 to 20.'), findsOneWidget);
      expect(info.info.offers.deliveryFee, 0, reason: 'not saved yet');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Meals before the free one'),
        '8',
      );
      await tester.tap(find.text('Save offers'));
      await tester.pumpAndSettle();

      final saved = info.info.offers;
      expect(saved.deliveryFee, 12);
      expect(saved.freeDeliveryMin, isNull);
      expect(saved.freeItems.map((offer) => offer.menuItemId), ['drink_pepsi']);
      expect(saved.mealCardMeals, 8);
      expect(find.text('Offers saved.'), findsOneWidget);

      // Saved for the next time the app opens too.
      final reloaded = RestaurantInfoProvider();
      await reloaded.load();
      expect(reloaded.info.offers.deliveryFee, 12);
      expect(tester.takeException(), isNull);
    });

    testWidgets('admin Offers tab fits at 360 px in Arabic', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _screen(
          const AdminScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('العروض'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('العروض'));
      await tester.pumpAndSettle();

      expect(find.text('رسوم التوصيل (ر.س)'), findsOneWidget);
      // Found once: the fee field scrolls out of the list on the way down.
      final list = tester.widget<Scrollable>(
        find
            .ancestor(
              of: find.text('رسوم التوصيل (ر.س)'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.scrollUntilVisible(
        find.text('حفظ العروض'),
        200,
        scrollable: find.byWidget(list),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('meal card', () {
    test('the 7th meal is free after 6 demo orders', () {
      final loyalty = LoyaltyProvider(); // demo: 5 stamps
      expect(loyalty.mealStamps, 5);
      expect(loyalty.canUseFreeMealStamp, isFalse);
      expect(loyalty.redeemFreeMealStamp(), isFalse);

      loyalty.demoOrderCompleted();
      expect(loyalty.mealStamps, 6);
      expect(loyalty.redeemFreeMealStamp(), isTrue);
      expect(loyalty.mealStamps, 0);
      expect(loyalty.rewardCode, 'stamp_free_meal');
      expect(loyalty.discountForSubtotal(80, freeMealValue: 32.5), 32.5);

      // The free meal order does not earn a new stamp.
      loyalty.demoOrderCompleted();
      loyalty.clearRedeemedReward();
      expect(loyalty.mealStamps, 0);
      loyalty.demoOrderCompleted();
      expect(loyalty.mealStamps, 1);
    });

    test('the admin sets how many meals earn a free one', () {
      final loyalty =
          LoyaltyProvider() // demo: 5 stamps
            ..configureMealCard(enabled: true, mealsNeeded: 3);
      expect(loyalty.canUseFreeMealStamp, isTrue);
      expect(loyalty.redeemFreeMealStamp(), isTrue);
      expect(loyalty.mealStamps, 2);

      loyalty.cancelFreeMeal();
      expect(loyalty.mealStamps, 5, reason: 'stamps come back');
      expect(loyalty.hasRedeemedReward, isFalse);
    });

    test('switching the meal card off removes a chosen free meal', () {
      final loyalty = LoyaltyProvider()
        ..configureMealCard(enabled: true, mealsNeeded: 3)
        ..redeemFreeMealStamp();
      loyalty.configureMealCard(enabled: false, mealsNeeded: 3);
      expect(loyalty.hasRedeemedReward, isFalse);
      expect(loyalty.mealStamps, 5);
      expect(loyalty.canUseFreeMealStamp, isFalse);
      loyalty.demoOrderCompleted();
      expect(loyalty.mealStamps, 5, reason: 'no stamps while it is off');
    });

    test('live stamps are held until the order is placed', () async {
      final loyalty = LoyaltyProvider(service: _FakeLoyaltyService(stamps: 6));
      await loyalty.refresh();
      expect(loyalty.canUseFreeMealStamp, isTrue);
      expect(loyalty.redeemFreeMealStamp(), isTrue);
      expect(loyalty.mealStamps, 0);

      loyalty.clearRedeemedReward();
      expect(loyalty.mealStamps, 6, reason: 'nothing spent yet');
      loyalty.dispose();
    });

    testWidgets('Home meal card lets the customer use the free meal', (
      tester,
    ) async {
      _phone(tester, height: 900);
      final loyalty = LoyaltyProvider(service: _FakeLoyaltyService(stamps: 6));
      await loyalty.refresh();
      const l10n = AppLocalizations(Locale('ar', 'SA'));

      await tester.pumpWidget(
        _screen(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: OffersCard(),
            ),
          ),
          loyalty: loyalty,
          locale: const Locale('ar', 'SA'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.text('Meal card')), findsOneWidget);
      expect(find.text(l10n.mealStampsProgress(6, 6)), findsOneWidget);
      expect(find.text(l10n.text('DEMO')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text(l10n.text('Use my free meal')));
      await tester.tap(find.text(l10n.text('Use my free meal')));
      await tester.pumpAndSettle();
      expect(loyalty.rewardCode, 'stamp_free_meal');
      expect(find.text(l10n.text('Use my free meal')), findsNothing);
    });
  });
}
