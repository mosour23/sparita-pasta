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
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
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

        expect(
          Directionality.of(tester.element(find.byType(CheckoutScreen))),
          locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );

        await tester.tap(
          find.text(AppLocalizations(locale).text('Place Order')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations(locale).text('Required')),
          findsNWidgets(4),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'connected checkout and confirmation fit at 360x800 in ${locale.languageCode}',
      (tester) async {
        SupabaseConfig.debugOrderServiceOverride = _NeverCalledOrderService();
        addTearDown(() => SupabaseConfig.debugOrderServiceOverride = null);
        _setViewport(tester);
        final l10n = AppLocalizations(locale);

        await tester.pumpWidget(_checkoutApp(locale: locale, textScale: 1.8));
        await tester.pumpAndSettle();
        expect(
          find.text(
            l10n.text(
              'Your order is sent to the restaurant. Pay when you receive it; no payment is taken in the app.',
            ),
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text(l10n.text('Subtotal excl. VAT')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(l10n.text('Rewards and promo code')), findsNothing);
        expect(tester.takeException(), isNull);

        final context = tester.element(find.byType(CheckoutScreen));
        showDemoOrderSuccessDialog(
          context,
          order: const {
            'order_number': 'SP-1A2B3C4D',
            'total_sar': 15.0,
            'customer_name': 'Customer',
            'customer_phone': '+966551234567',
          },
          isDemo: false,
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            l10n.text(
              'Your order was sent to the restaurant. Pay when you receive it.',
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(l10n.text('Order number')), findsOneWidget);
        expect(find.text('SP-1A2B3C4D'), findsOneWidget);
        expect(tester.takeException(), isNull);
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
        expect(find.byType(TextFormField), findsNWidgets(3));

        await tester.tap(
          find.text(AppLocalizations(locale).text('Pay & Confirm Order')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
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
        expect(find.text(l10n.text('Restaurant branch')), findsOneWidget);
        expect(find.text(l10n.text('Al-Nuqra Branch')), findsOneWidget);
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
        expect(tester.takeException(), isNull);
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

      await tester.scrollUntilVisible(
        find.text('Restaurant admin'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restaurant admin'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminScreen), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('No demo orders yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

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

    await tester.tap(find.text('حجز'));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(ReservationScreen))),
      TextDirection.rtl,
    );
    const arabic = AppLocalizations(Locale('ar', 'SA'));
    expect(
      find.text(arabic.text('Make it a special occasion')),
      findsOneWidget,
    );
    expect(find.text(arabic.text('Confirm Reservation')), findsOneWidget);

    await tester.tap(find.text('الملف الشخصي'));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(ProfileScreen))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });
}

void _setViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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
  );
}

class _NeverCalledOrderService implements OrderService {
  @override
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params) =>
      throw StateError('Layout test must not place an order');
}
