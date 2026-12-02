import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/category_model.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/models/restaurant_branch.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/catalog_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/screens/cart_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/screens/profile_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/utils/saudi_formatters.dart';
import 'package:restaurant_ordering_app/widgets/category_chip_list.dart';
import 'package:restaurant_ordering_app/widgets/food_item_options_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in const [Locale('en', 'SA'), Locale('ar', 'SA')]) {
    testWidgets(
      'category chips show full labels at 360px in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(
          _localizedApp(
            locale,
            Scaffold(
              body: SizedBox(
                height: 110,
                child: CategoryChipList(
                  categories: CategoryModel.mock(),
                  selectedCategoryId: null,
                  onCategorySelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final categoryLabel = locale.languageCode == 'ar'
            ? 'مقبلات'
            : 'Appetizers';
        await tester.ensureVisible(find.text(categoryLabel));
        final labelRect = tester.getRect(find.text(categoryLabel));
        expect(labelRect.width, greaterThan(40));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'dish extras have price tags and RTL content in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(const RestaurantApp());
        await tester.pumpAndSettle();
        Provider.of<LanguageProvider>(
          tester.element(find.byType(HomeScreen)),
          listen: false,
        ).setLanguageCode(locale.languageCode);
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(HomeScreen));
        final sheet = showFoodItemOptionsSheet(
          context,
          FoodItemModel.mockPopular().first,
        );
        await tester.pumpAndSettle();

        final priceLabel = locale.languageCode == 'ar'
            ? 'السعر يُحدد لاحقًا'
            : 'Price TBD';
        expect(find.text(priceLabel), findsNWidgets(3));
        expect(
          Directionality.of(tester.element(find.byType(BottomSheet))),
          locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('Sparita Pasta'),
          ),
          findsNothing,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is ModalBarrier && (widget.color?.alpha ?? 0) > 0,
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);

        await tester.tapAt(const Offset(10, 100));
        await tester.pumpAndSettle();
        await sheet;
      },
    );

    testWidgets(
      'cart retains options and readable price after checkout in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        final item = FoodItemModel.mockPopular().first;
        final cart = CartProvider()
          ..addItem(item, selectedOptions: const ['Extra cheese']);
        await tester.pumpWidget(_cartApp(locale: locale, cart: cart));
        await tester.pumpAndSettle();

        final optionLabel = locale.languageCode == 'ar'
            ? 'الخيارات: جبن إضافي'
            : 'Options: Extra cheese';
        expect(find.text(optionLabel), findsOneWidget);
        final price = SaudiFormatters.formatSar(
          15,
          arabic: locale.languageCode == 'ar',
          arabicNumerals: locale.languageCode == 'ar',
        );
        expect(find.text(price), findsNWidgets(2));
        expect(
          find.text(
            locale.languageCode == 'ar' ? 'ملاحظات الطلب' : 'Order notes',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            locale.languageCode == 'ar'
                ? 'تعليمات لهذا الصنف'
                : 'Instructions for this item',
          ),
          findsOneWidget,
        );

        for (final tooltip in ['Decrease quantity', 'Increase quantity']) {
          final rect = tester.getRect(find.byTooltip(tooltip));
          expect(rect.width, greaterThanOrEqualTo(44));
          expect(rect.height, greaterThanOrEqualTo(44));
        }

        await tester.tap(
          find.text(AppLocalizations(locale).text('Proceed to Checkout')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CheckoutScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(CheckoutScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(CartScreen), findsOneWidget);
        expect(find.text(optionLabel), findsOneWidget);
        expect(find.text(price), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'profile branch and opening hours stay visible in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(_profileApp(locale));
        await tester.pumpAndSettle();

        final branch = 'Al-Nuqra Branch';
        final hours = locale.languageCode == 'ar'
            ? 'مفتوح يوميًا، ٢:٠٠ ظهرًا - ٣:٠٠ صباحًا'
            : 'Open daily, 2:00 PM - 3:00 AM';
        expect(find.byType(ProfileScreen), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(AppLocalizations(locale).text('Branches & Locations')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.text(AppLocalizations(locale).text(branch)),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text(hours).first);
        expect(find.text(hours), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('branch data normalizes legacy spelling and empty hours', () {
    const branch = RestaurantBranch(
      id: 'legacy',
      nameKey: 'Al-Nugra Branch',
      addressKey: 'Central, hail',
      phone: '0500000000',
      whatsappNumber: '966500000000',
      mapQuery: 'Hail',
      openingHoursEnglish: '',
    );
    expect(branch.localizedName(false), 'Al-Nuqra Branch');
    expect(branch.localizedAddress(false), 'Central, Hail');
    expect(
      branch.localizedOpeningHours(false),
      'Open daily, 2:00 PM - 3:00 AM',
    );
  });

  testWidgets(
    'home reserves space for floating cart and scrolls chef cards above it',
    (tester) async {
      _setViewport(tester);
      final cart = CartProvider();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CartProvider>.value(value: cart),
            ChangeNotifierProvider(create: (_) => CatalogProvider()),
            ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
          ],
          child: _localizedApp(const Locale('en', 'SA'), const HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      cart.addItem(FoodItemModel.mockPopular().first);
      await tester.pumpAndSettle();
      expect(cart.itemCount, 1);
      expect(find.text('View Cart'), findsOneWidget);
      expect(
        tester
            .widget<CustomScrollView>(
              find.descendant(
                of: find.byType(HomeScreen),
                matching: find.byType(CustomScrollView),
              ),
            )
            .slivers
            .whereType<SliverPadding>()
            .any(
              (widget) =>
                  widget.padding.resolve(TextDirection.ltr).bottom == 96,
            ),
        isTrue,
      );
      await tester.scrollUntilVisible(
        find.text('Caesar Salad').first,
        180,
        scrollable: find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Caesar Salad').first).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('View Cart')).top),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('priced optional extras appear and contribute to cart totals', (
    tester,
  ) async {
    _setViewport(tester);
    final item = FoodItemModel(
      id: 'priced_pasta',
      name: 'Pesto Pasta',
      description: 'Pasta with pesto sauce',
      categoryId: 'cat_pasta',
      price: 15,
      rating: 4.5,
      imageAsset: '',
      extraPrices: const {
        'Extra cheese': 2.5,
        'Extra chicken': 0,
        'Extra shrimp': 4,
      },
    );
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();
    final homeContext = tester.element(find.byType(HomeScreen));
    final cart = Provider.of<CartProvider>(homeContext, listen: false);
    showFoodItemOptionsSheet(homeContext, item);
    await tester.pumpAndSettle();

    expect(find.text('+ SAR 2.50'), findsOneWidget);
    expect(find.text('+ SAR 4.00'), findsOneWidget);
    expect(find.text('Price TBD'), findsOneWidget);

    await tester.tap(find.text('Extra cheese'));
    await tester.pumpAndSettle();
    const addWithExtraPrice = 'Add to Cart · SAR 17.50';
    expect(find.text(addWithExtraPrice), findsOneWidget);
    await tester.ensureVisible(find.text(addWithExtraPrice));
    await tester.pumpAndSettle();
    await tester.tap(find.text(addWithExtraPrice));
    await tester.pumpAndSettle();
    expect(cart.total, 17.5);
    expect(cart.items.single.selectedOptions, contains('Extra cheese'));
    expect(tester.takeException(), isNull);
  });

  test('Supabase food items read numeric optional extra prices', () {
    final item = FoodItemModel.fromSupabase({
      'id': 'priced',
      'name_en': 'Pasta',
      'description_en': '',
      'category_id': 'cat_pasta',
      'price_sar': 15,
      'option_groups': const [],
      'extra_prices': const {
        'Extra cheese': 2.5,
        'Extra chicken': '4.0',
        'Extra shrimp': null,
      },
    });

    expect(item.optionPrice('Extra cheese'), 2.5);
    expect(item.optionPrice('Extra chicken'), 4);
    expect(item.optionPrice('Extra shrimp'), 0);
  });
}

void _setViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _localizedApp(
  Locale locale,
  Widget home, {
  Map<String, WidgetBuilder> routes = const {},
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  theme: AppTheme.light,
  home: home,
  routes: routes,
);

Widget _profileApp(Locale locale) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => BranchProvider()),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
  ],
  child: _localizedApp(locale, const ProfileScreen()),
);

Widget _cartApp({required Locale locale, required CartProvider cart}) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<CartProvider>.value(value: cart),
        ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
        ChangeNotifierProvider(create: (_) => BranchProvider()),
      ],
      child: _localizedApp(
        locale,
        const CartScreen(),
        routes: {'/checkout': (_) => const CheckoutScreen()},
      ),
    );
