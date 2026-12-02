import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/screens/payment_screen.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';
import 'package:restaurant_ordering_app/screens/profile_screen.dart';
import 'package:restaurant_ordering_app/screens/search_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/utils/saudi_formatters.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in const [Locale('en', 'SA'), Locale('ar', 'SA')]) {
    testWidgets(
      'checkout validates required fields and fits at 360x800 in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(_checkoutApp(locale: locale, textScale: 1.8));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations(locale);

        expect(
          Directionality.of(tester.element(find.byType(CheckoutScreen))),
          locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );

        await tester.tap(find.text(l10n.text('Place Order')));
        await tester.pumpAndSettle();

        expect(find.text(l10n.text('Required')), findsNWidgets(4));
        final nameField = find.widgetWithText(
          TextFormField,
          l10n.text('Full name'),
        );
        final editableName = find.descendant(
          of: nameField,
          matching: find.byType(EditableText),
        );
        expect(
          tester.widget<EditableText>(editableName).focusNode.hasFocus,
          isTrue,
        );
        expect(find.text(l10n.text('Demo order saved')), findsNothing);

        await tester.enterText(nameField, 'Sam Example');
        await tester.pumpAndSettle();
        expect(find.text(l10n.text('Required')), findsNWidgets(3));

        final loyaltyHeadline = tester.getRect(
          find.text(l10n.loyaltyPointsAvailable(320)),
        );
        final loyaltyBadge = tester.getRect(find.text(l10n.text('DEMO')));
        expect(loyaltyHeadline.overlaps(loyaltyBadge), isFalse);

        final placeOrder = tester.getRect(find.text(l10n.text('Place Order')));
        expect(placeOrder.left, greaterThanOrEqualTo(0));
        expect(placeOrder.right, lessThanOrEqualTo(360));
        _expectNoFlutterException(tester);
      },
    );

    testWidgets(
      'payment fields and footer fit at 360x800 in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(_paymentApp(locale: locale, textScale: 1.8));
        await tester.pumpAndSettle();

        expect(find.byType(PaymentScreen), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byType(PaymentScreen))),
          locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        final paymentScroll = find.descendant(
          of: find.byType(PaymentScreen),
          matching: find.byType(SingleChildScrollView),
        );
        expect(tester.getSize(paymentScroll).height, greaterThan(0));
        expect(find.byType(TextFormField), findsNWidgets(3));

        final payButton = tester.getRect(
          find.text(AppLocalizations(locale).text('Pay & Confirm Order')),
        );
        expect(payButton.left, greaterThanOrEqualTo(0));
        expect(payButton.right, lessThanOrEqualTo(360));

        await tester.tap(
          find.text(AppLocalizations(locale).text('Pay & Confirm Order')),
        );
        await tester.pumpAndSettle();

        _expectNoFlutterException(tester);
      },
    );

    testWidgets(
      'confirmation keeps submitted values and reference readable in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        final order = <String, dynamic>{
          'order_number': 'DEMO-12345678901234567890',
          'total_sar': 15.0,
          'customer_name': 'Demo Customer',
          'customer_phone': '0501234567',
          'delivery_address': '12 Demo Street, Demo District',
          'branch_name': 'Al-Nuqra Branch',
        };

        await tester.pumpWidget(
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
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () =>
                        showDemoOrderSuccessDialog(context, order: order),
                    child: const Text('Open confirmation'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open confirmation'));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations(locale);
        expect(find.text(l10n.text('Order confirmed')), findsOneWidget);
        expect(find.text(order['order_number'] as String), findsOneWidget);
        expect(find.text('Demo Customer'), findsOneWidget);
        expect(find.text('0501234567'), findsOneWidget);
        expect(find.text('12 Demo Street, Demo District'), findsOneWidget);
        final branchLabel = l10n.text('Restaurant branch');
        expect(find.text(branchLabel), findsOneWidget);
        expect(find.text('Al-Nuqra Branch'), findsOneWidget);
        final branchLabelRect = tester.getRect(find.text(branchLabel));
        final branchNameRect = tester.getRect(find.text('Al-Nuqra Branch'));
        expect(branchNameRect.top, greaterThan(branchLabelRect.bottom));
        expect(
          find.text(
            SaudiFormatters.formatSar(
              15,
              arabic: locale.languageCode == 'ar',
              arabicNumerals: locale.languageCode == 'ar',
            ),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(find.text(order['order_number'] as String))
              .maxLines,
          1,
        );
        expect(
          Directionality.of(
            tester.element(find.text(order['order_number'] as String)),
          ),
          TextDirection.ltr,
        );
        expect(
          Directionality.of(tester.element(find.text('0501234567'))),
          TextDirection.ltr,
        );
        final formattedTotal = SaudiFormatters.formatSar(
          15,
          arabic: locale.languageCode == 'ar',
          arabicNumerals: locale.languageCode == 'ar',
        );
        expect(
          Directionality.of(tester.element(find.text(formattedTotal))),
          TextDirection.ltr,
        );
        _expectNoFlutterException(tester);
      },
    );

    testWidgets(
      'checkout confirmation shows entered customer details in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(_checkoutApp(locale: locale, textScale: 1.2));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations(locale);
        await _enterCheckoutValue(
          tester,
          l10n.text('Full name'),
          'Sam Example',
        );
        await _enterCheckoutValue(
          tester,
          l10n.text('Contact phone'),
          '0501234567',
        );
        await _enterCheckoutValue(
          tester,
          l10n.text('Street and building'),
          '12 Demo Street',
        );
        await _enterCheckoutValue(
          tester,
          l10n.text('District / area'),
          'Demo District',
        );
        tester.testTextInput.hide();
        await tester.pumpAndSettle();

        await tester.tap(find.text(l10n.text('Place Order')));
        await tester.pumpAndSettle();

        expect(find.text(l10n.text('Demo order saved')), findsOneWidget);
        expect(find.text('Sam Example').last, findsOneWidget);
        expect(find.text('0501234567').last, findsOneWidget);
        expect(find.text('12 Demo Street, Demo District'), findsOneWidget);
        _expectNoFlutterException(tester);
      },
    );
  }

  testWidgets(
    'Reserve, Profile, and Admin tabs stay rendered and preserve state',
    (tester) async {
      _setViewport(tester);
      await tester.pumpWidget(const RestaurantApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reserve'));
      await tester.pumpAndSettle();
      expect(find.byType(ReservationScreen), findsOneWidget);
      expect(find.text('Make it a special occasion'), findsOneWidget);
      expect(find.text('Date and time'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Add one guest'));
      await tester.tap(find.byTooltip('Add one guest'));
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Choose app language'), findsOneWidget);

      await tester.tap(find.text('Restaurant admin'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminScreen), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      await tester.ensureVisible(find.text('Reservations').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reservations').first);
      await tester.pumpAndSettle();
      expect(find.text('No reservations yet'), findsOneWidget);
      _expectNoFlutterException(tester);
    },
  );

  testWidgets('tab-embedded Home keeps content visible with a populated cart', (
    tester,
  ) async {
    _setViewport(tester);
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    final home = find.byType(HomeScreen);
    final homeContext = tester.element(home);
    Provider.of<CartProvider>(
      homeContext,
      listen: false,
    ).addItem(FoodItemModel.mockPopular().first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Menu').last);
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();

    expect(find.text('What are you craving today?'), findsOneWidget);
    expect(find.text('View Cart'), findsOneWidget);
    final homeScaffold = tester.widget<Scaffold>(
      find.descendant(of: home, matching: find.byType(Scaffold)).first,
    );
    expect(homeScaffold.bottomNavigationBar, isNull);

    final cartRect = tester.getRect(find.text('View Cart'));
    final headlineRect = tester.getRect(
      find.text('What are you craving today?'),
    );
    final bottomNavigationRect = tester.getRect(find.byType(NavigationBar));
    expect(cartRect.overlaps(headlineRect), isFalse);
    expect(cartRect.bottom, lessThanOrEqualTo(bottomNavigationRect.top));
    _expectNoFlutterException(tester);
  });

  testWidgets('checkout named route returns to the previous screen', (
    tester,
  ) async {
    _setViewport(tester);
    await tester.pumpWidget(_checkoutNavigationApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Checkout'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(find.text('Checkout'), findsOneWidget);
    _expectNoFlutterException(tester);

    Navigator.of(tester.element(find.byType(CheckoutScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Open Checkout'), findsOneWidget);
    expect(find.byType(CheckoutScreen), findsNothing);
    _expectNoFlutterException(tester);
  });

  testWidgets('Arabic tab navigation and Reserve content use RTL', (
    tester,
  ) async {
    _setViewport(tester);
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();
    Provider.of<LanguageProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    ).setLanguageCode('ar');
    await tester.pumpAndSettle();

    expect(find.text('مختارات الشيف'), findsOneWidget);
    expect(find.text('سلطة سيزر'), findsOneWidget);

    await tester.tap(find.text('القائمة'));
    await tester.pumpAndSettle();
    expect(find.text('ابحث عن الأطباق'), findsOneWidget);
    expect(find.text('الأطباق الشائعة'), findsOneWidget);
    expect(find.text('سلطة سيزر'), findsOneWidget);

    Navigator.of(tester.element(find.byType(SearchScreen))).pushNamed('/admin');
    await tester.pumpAndSettle();
    expect(find.byType(AdminScreen), findsOneWidget);
    expect(find.text('الحجوزات'), findsOneWidget);
    Navigator.of(tester.element(find.byType(AdminScreen))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('حجز'));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(ReservationScreen))),
      TextDirection.rtl,
    );
    expect(find.text('اجعلها مناسبة مميزة'), findsOneWidget);
    expect(find.text('تأكيد الحجز'), findsOneWidget);

    await tester.tap(find.text('الملف الشخصي'));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(ProfileScreen))),
      TextDirection.rtl,
    );
    _expectNoFlutterException(tester);
  });
}

void _setViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _expectNoFlutterException(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

Future<void> _enterCheckoutValue(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label);
  expect(field, findsOneWidget);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Widget _checkoutApp({required Locale locale, required double textScale}) {
  final cart = CartProvider()..addItem(FoodItemModel.mockPopular().first);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CartProvider>.value(value: cart),
      ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
      ChangeNotifierProvider(create: (_) => BranchProvider()),
    ],
    child: _localizedMaterialApp(
      locale: locale,
      textScale: textScale,
      home: const CheckoutScreen(),
    ),
  );
}

Widget _checkoutNavigationApp() {
  final cart = CartProvider()..addItem(FoodItemModel.mockPopular().first);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CartProvider>.value(value: cart),
      ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
      ChangeNotifierProvider(create: (_) => BranchProvider()),
    ],
    child: _localizedMaterialApp(
      locale: const Locale('en', 'SA'),
      textScale: 1.2,
      routes: {'/checkout': (_) => const CheckoutScreen()},
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pushNamed('/checkout'),
              child: const Text('Open Checkout'),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _paymentApp({required Locale locale, required double textScale}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => CartProvider()),
      ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ],
    child: _localizedMaterialApp(
      locale: locale,
      textScale: textScale,
      home: const PaymentScreen(
        order: {'order_number': 'DEMO-1234567890', 'total_sar': 15.0},
        items: [],
      ),
    ),
  );
}

Widget _localizedMaterialApp({
  required Locale locale,
  required double textScale,
  required Widget home,
  Map<String, WidgetBuilder> routes = const {},
}) {
  return MaterialApp(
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
    home: home,
    routes: routes,
  );
}
