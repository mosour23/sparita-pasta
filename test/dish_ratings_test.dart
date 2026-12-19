import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/rating_service.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/dish_rating.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/catalog_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/profile_screen.dart';
import 'package:restaurant_ordering_app/screens/rate_dishes_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/widgets/popular_item_card.dart';

/// Dish ratings from the owner's September notes: customers rate dishes
/// from completed orders, the menu shows the average, the admin can hide a
/// rating.
Widget _screen(
  Widget home, {
  CatalogProvider? catalog,
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider(create: (_) => BranchProvider()),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ChangeNotifierProvider(create: (_) => RestaurantInfoProvider()),
    ChangeNotifierProvider<CatalogProvider>.value(
      value: catalog ?? CatalogProvider(),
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
    routes: {'/rate-dishes': (_) => const RateDishesScreen()},
  ),
);

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Saves a demo order with the given dishes, as checkout does.
Future<void> _demoOrder(
  List<String> menuItemIds, {
  String status = 'pending',
  String number = 'DEMO-1',
}) => AdminRepository.demo().saveDemoOrder(
  order: {
    'id': 'order_$number',
    'order_number': number,
    'status': status,
    'created_at': DateTime.now().toIso8601String(),
    'total_sar': 30,
  },
  items: [
    for (final id in menuItemIds)
      {'menu_item_id': id, 'item_name_snapshot': id, 'quantity': 1},
  ],
);

class _FakeRatingService implements RatingService {
  _FakeRatingService({this.dishes = const [], this.error});

  final List<RateableDish> dishes;
  final Object? error;
  final List<(String, int, String)> saved = [];

  @override
  bool get isDemo => false;

  @override
  Future<List<RateableDish>> dishesToRate() async => dishes;

  @override
  Future<void> rateDish(
    String menuItemId,
    int stars, {
    String comment = '',
  }) async {
    if (error != null) {
      throw RatingSubmissionException(ratingErrorMessage(error!));
    }
    saved.add((menuItemId, stars, comment));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AdminRepository.resetDemoRatings();
  });

  group('rating figures', () {
    test('hidden ratings do not count and averages round to one place', () {
      final summary = summarizeRatings(const [
        DishRating(id: '1', menuItemId: 'a', dishName: 'A', stars: 5),
        DishRating(id: '2', menuItemId: 'a', dishName: 'A', stars: 4),
        DishRating(id: '3', menuItemId: 'a', dishName: 'A', stars: 4),
        DishRating(
          id: '4',
          menuItemId: 'a',
          dishName: 'A',
          stars: 1,
          isHidden: true,
        ),
        DishRating(
          id: '5',
          menuItemId: 'b',
          dishName: 'B',
          stars: 2,
          isHidden: true,
        ),
      ]);
      expect(summary['a']!.average, 4.3);
      expect(summary['a']!.count, 3);
      expect(summary.containsKey('b'), isFalse);
    });

    test('the menu reads the average and count from the database', () {
      final item = FoodItemModel.fromSupabase({
        'id': 'pz',
        'name_en': 'Pizza',
        'price_sar': 30,
        'rating_average': 4.5,
        'rating_count': 12,
      });
      expect(item.rating, 4.5);
      expect(item.ratingCount, 12);

      final before = FoodItemModel.fromSupabase({
        'id': 'pz',
        'name_en': 'Pizza',
        'price_sar': 30,
      });
      expect(before.rating, 0);
      expect(before.ratingCount, 0);
    });

    test('admin rows read the dish name and order number', () {
      final rating = DishRating.fromMap({
        'id': 'r1',
        'menu_item_id': 'pz',
        'stars': 4,
        'comment': 'Tasty',
        'is_hidden': false,
        'updated_at': '2026-12-19T10:00:00Z',
        'menu_items': {'name_en': 'Pizza', 'name_ar': 'بيتزا'},
        'orders': {'order_number': 'SP-1234'},
      });
      expect(rating.localizedDishName(false), 'Pizza');
      expect(rating.localizedDishName(true), 'بيتزا');
      expect(rating.orderNumber, 'SP-1234');
      expect(rating.stars, 4);
    });

    test('database errors become messages with Arabic text', () {
      PostgrestException db(String message) =>
          PostgrestException(message: message);
      final messages = {
        ratingErrorMessage(
          db('Only dishes from completed orders can be rated'),
        ): 'You can rate this dish once the restaurant completes your order.',
        ratingErrorMessage(db('Choose from 1 to 5 stars')):
            'Choose from 1 to 5 stars.',
        ratingErrorMessage(db('Comment is too long')):
            'Please keep your comment under 300 characters.',
        ratingErrorMessage(db('Could not find the function public.rate_dish')):
            ratingsNotSetUpMessage,
        ratingErrorMessage(Exception('offline')): connectionProblemMessage,
      };
      messages.forEach((actual, expected) => expect(actual, expected));
      const arabic = AppLocalizations(Locale('ar', 'SA'));
      for (final message in messages.values) {
        expect(arabic.text(message), isNot(message), reason: message);
      }
    });

    test('a rating needs 1 to 5 stars and a short comment', () {
      expect(ratingInputProblem(0, ''), 'Choose from 1 to 5 stars.');
      expect(ratingInputProblem(6, ''), 'Choose from 1 to 5 stars.');
      expect(
        ratingInputProblem(3, 'x' * 301),
        'Please keep your comment under 300 characters.',
      );
      expect(ratingInputProblem(5, 'Great'), isNull);
    });
  });

  group('customer rates dishes (demo mode)', () {
    testWidgets('no orders yet: explains how to start', (tester) async {
      await tester.pumpWidget(_screen(const RateDishesScreen()));
      await tester.pumpAndSettle();
      expect(find.text('No dishes to rate yet'), findsOneWidget);
      expect(
        find.text(
          'Place a demo order, then come back here to rate its dishes.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Demo mode: ratings stay on this phone and are not sent to the restaurant.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Profile opens the ratings screen', (tester) async {
      _view(tester, const Size(800, 3000));
      await tester.pumpWidget(_screen(const ProfileScreen()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Rate your dishes'));
      await tester.tap(find.text('Rate your dishes'));
      await tester.pumpAndSettle();
      expect(find.byType(RateDishesScreen), findsOneWidget);
    });

    testWidgets('rates a dish, then the menu shows the new average', (
      tester,
    ) async {
      _view(tester, const Size(800, 1600));
      final semantics = tester.ensureSemantics();
      await _demoOrder(['item_2', 'item_4']);
      await _demoOrder(['item_5'], status: 'cancelled', number: 'DEMO-2');
      final catalog = CatalogProvider();
      await tester.pumpWidget(
        _screen(const RateDishesScreen(), catalog: catalog),
      );
      await tester.pumpAndSettle();

      expect(find.text('Margherita'), findsOneWidget);
      expect(find.text('Pesto Pasta'), findsOneWidget);
      // Dishes from a cancelled order can't be rated.
      expect(find.text('Pepperoni Pizza'), findsNothing);
      expect(find.text('Not rated yet'), findsNWidgets(2));

      await tester.tap(find.widgetWithText(TextButton, 'Rate').first);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save rating');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(find.text('Tap a star'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('rate_star_4')));
      await tester.pump();
      expect(find.text('4 stars'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Crispy base  ');
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('Thanks! Your rating was saved.'), findsOneWidget);
      expect(find.text('Not rated yet'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('4 stars')), findsOneWidget);

      final margherita = catalog.items.singleWhere((i) => i.id == 'item_2');
      expect(margherita.rating, 4.0);
      expect(margherita.ratingCount, 1);

      final ratings = await AdminRepository.demo().ratings();
      expect(ratings.single.comment, 'Crispy base');
      expect(ratings.single.orderNumber, 'DEMO-1');

      // Changing the rating keeps one rating per dish.
      await tester.tap(find.widgetWithText(TextButton, 'Change'));
      await tester.pumpAndSettle();
      expect(find.text('4 stars'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rate_star_2')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save rating'));
      await tester.pumpAndSettle();
      final updated = await AdminRepository.demo().ratings();
      expect(updated.single.stars, 2);
      expect(catalog.items.singleWhere((i) => i.id == 'item_2').rating, 2.0);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('dish cards show the average and how many ratings', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rated = FoodItemModel.mockPopular().first.withRating(4.5, 12);
      await tester.pumpWidget(
        _screen(Scaffold(body: PopularItemCard(item: rated))),
      );
      await tester.pumpAndSettle();
      expect(find.text('4.5 (12)'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Rated 4.5 out of 5 from 12 ratings')),
        findsOneWidget,
      );

      // The sample menu's example stars have no count.
      await tester.pumpWidget(
        _screen(
          Scaffold(body: PopularItemCard(item: FoodItemModel.mockPopular()[1])),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4.8'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('fits in Arabic at 360 px with large text', (tester) async {
      _view(tester, const Size(360, 800));
      await _demoOrder(['item_2', 'pizza_chicken_dynamite']);
      await tester.pumpWidget(
        _screen(
          const RateDishesScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('قيّم أطباقك'), findsOneWidget);
      expect(find.text('لم تقيّمه بعد'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(TextButton, 'قيّم').first);
      await tester.pumpAndSettle();
      expect(find.text('كيف كان؟'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rate_star_5')));
      await tester.pump();
      expect(find.text('5 نجوم'), findsOneWidget);
      expect(find.text('حفظ التقييم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('customer rates dishes (connected)', () {
    testWidgets('sends the stars and comment to the database', (tester) async {
      final service = _FakeRatingService(
        dishes: const [RateableDish(menuItemId: 'pz', name: 'Pizza')],
      );
      await tester.pumpWidget(_screen(RateDishesScreen(service: service)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Demo mode'), findsNothing);

      await tester.tap(find.widgetWithText(TextButton, 'Rate'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rate_star_5')));
      await tester.enterText(find.byType(TextField), 'Best pizza');
      await tester.tap(find.widgetWithText(FilledButton, 'Save rating'));
      await tester.pumpAndSettle();
      expect(service.saved.single, ('pz', 5, 'Best pizza'));
    });

    testWidgets('an order that is not completed explains why', (tester) async {
      final service = _FakeRatingService(
        dishes: const [RateableDish(menuItemId: 'pz', name: 'Pizza')],
        error: const PostgrestException(
          message: 'Only dishes from completed orders can be rated',
        ),
      );
      await tester.pumpWidget(_screen(RateDishesScreen(service: service)));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Rate'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rate_star_3')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save rating'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You can rate this dish once the restaurant completes your order.',
        ),
        findsOneWidget,
      );
      // The sheet stays open so nothing is lost.
      expect(find.text('How was it?'), findsOneWidget);
    });

    testWidgets('no completed orders yet', (tester) async {
      await tester.pumpWidget(
        _screen(RateDishesScreen(service: _FakeRatingService())),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'When the restaurant completes one of your orders, its dishes appear here so you can rate them.',
        ),
        findsOneWidget,
      );
    });
  });

  group('admin ratings', () {
    Future<void> openRatingsTab(WidgetTester tester, String label) async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('the owner reads comments and hides a rating', (tester) async {
      _view(tester, const Size(800, 1600));
      await _demoOrder(['item_2']);
      AdminRepository.demo().saveDemoRating(
        menuItemId: 'item_2',
        stars: 1,
        comment: 'Too salty',
      );
      final catalog = CatalogProvider()..applyDemoRatings();
      expect(catalog.items.singleWhere((i) => i.id == 'item_2').rating, 1.0);

      await tester.pumpWidget(_screen(const AdminScreen(), catalog: catalog));
      await openRatingsTab(tester, 'Ratings');

      expect(find.text('1 rating, 0 hidden'), findsOneWidget);
      expect(find.text('Too salty'), findsOneWidget);
      expect(find.text('Margherita'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Hide'));
      await tester.pumpAndSettle();
      expect(find.text('1 rating, 1 hidden'), findsOneWidget);
      expect(find.text('Hidden'), findsOneWidget);
      expect(AdminRepository.demoRatingSummaries(), isEmpty);
      // Back to the sample stars on the menu.
      expect(catalog.items.singleWhere((i) => i.id == 'item_2').rating, 4.8);

      await tester.tap(find.widgetWithText(TextButton, 'Show'));
      await tester.pumpAndSettle();
      expect(find.text('1 rating, 0 hidden'), findsOneWidget);
      expect(AdminRepository.demoRatingSummaries()['item_2']!.count, 1);
    });

    testWidgets('a hidden rating stays hidden when the customer changes it', (
      tester,
    ) async {
      await _demoOrder(['item_2']);
      final repository = AdminRepository.demo();
      repository.saveDemoRating(menuItemId: 'item_2', stars: 1);
      final id = (await repository.ratings()).single.id;
      await repository.setRatingHidden(id, true);
      repository.saveDemoRating(menuItemId: 'item_2', stars: 5);
      final rating = (await repository.ratings()).single;
      expect(rating.stars, 5);
      expect(rating.isHidden, isTrue);
    });

    testWidgets('no ratings yet, in Arabic at 360 px', (tester) async {
      _view(tester, const Size(360, 800));
      await tester.pumpWidget(
        _screen(
          const AdminScreen(),
          locale: const Locale('ar', 'SA'),
          textScale: 1.3,
        ),
      );
      await openRatingsTab(tester, 'التقييمات');
      expect(find.text('لا توجد تقييمات بعد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
