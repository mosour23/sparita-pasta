import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/loyalty_service.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/category_model.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/widgets/flash_deals_section.dart';
import 'package:restaurant_ordering_app/widgets/loyalty_points_card.dart';

/// Covers the owner's September notes: Flash Deals, the boxes, the owner's
/// points rewards and the 6+1 meal card.
class _FakeLoyaltyService implements LoyaltyService {
  _FakeLoyaltyService({required this.points, required this.stamps});

  int points;
  int stamps;

  @override
  Future<int> fetchPoints() async => points;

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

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

  group('owner rewards', () {
    test('Free Pepsi costs 300 points and Free Salad 500', () {
      final loyalty = LoyaltyProvider(); // demo: 320 points
      expect(loyalty.redeemFreeSalad(), isFalse, reason: 'needs 500');
      expect(loyalty.redeemFreePepsi(), isTrue);
      expect(loyalty.points, 20);
      expect(loyalty.rewardCode, 'free_pepsi');
      expect(
        loyalty.discountForSubtotal(40),
        LoyaltyProvider.freePepsiDiscount,
      );
    });

    test('Free Salad code and discount', () async {
      final loyalty = LoyaltyProvider(
        service: _FakeLoyaltyService(points: 600, stamps: 0),
      );
      await loyalty.refresh();
      expect(loyalty.redeemFreeSalad(), isTrue);
      expect(loyalty.points, 100, reason: 'points are only held');
      expect(loyalty.rewardCode, 'free_salad');
      expect(
        loyalty.discountForSubtotal(50),
        LoyaltyProvider.freeSaladDiscount,
      );
      expect(loyalty.discountForSubtotal(10), 10, reason: 'never above order');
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

    test('live stamps are held until the order is placed', () async {
      final loyalty = LoyaltyProvider(
        service: _FakeLoyaltyService(points: 0, stamps: 6),
      );
      await loyalty.refresh();
      expect(loyalty.canUseFreeMealStamp, isTrue);
      expect(loyalty.redeemFreeMealStamp(), isTrue);
      expect(loyalty.mealStamps, 0);

      loyalty.clearRedeemedReward();
      expect(loyalty.mealStamps, 6, reason: 'nothing spent yet');
    });

    testWidgets('rewards card shows the owner rewards and meal card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final loyalty = LoyaltyProvider(
        service: _FakeLoyaltyService(points: 320, stamps: 6),
      );
      await loyalty.refresh();
      const l10n = AppLocalizations(Locale('ar', 'SA'));

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: loyalty,
          child: _wrap(
            const Padding(
              padding: EdgeInsets.all(16),
              child: LoyaltyPointsCard(),
            ),
            locale: const Locale('ar', 'SA'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.text('Free Delivery')), findsOneWidget);
      expect(find.text(l10n.text('Free Pepsi')), findsOneWidget);
      expect(find.text(l10n.text('Free Salad')), findsOneWidget);
      expect(find.text(l10n.text('Meal card')), findsOneWidget);
      expect(find.text(l10n.mealStampsProgress(6, 6)), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text(l10n.text('Use my free meal')));
      await tester.tap(find.text(l10n.text('Use my free meal')));
      await tester.pumpAndSettle();
      expect(loyalty.rewardCode, 'stamp_free_meal');
      expect(find.text(l10n.text('Use my free meal')), findsNothing);
    });
  });
}
