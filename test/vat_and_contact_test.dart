import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/models/restaurant_branch.dart';
import 'package:restaurant_ordering_app/models/restaurant_info.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/screens/cart_screen.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/screens/profile_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';
import 'package:restaurant_ordering_app/utils/saudi_formatters.dart';
import 'package:restaurant_ordering_app/utils/vat.dart';

void main() {
  tearDown(AdminRepository.resetDemoRestaurantInfo);

  group('VatBreakdown (prices include 15% VAT)', () {
    test('splits a total into price before VAT and VAT', () {
      final vat = VatBreakdown.fromInclusiveTotal(115);
      expect(vat.vat, 15);
      expect(vat.totalExclVat, 100);
      expect(vat.totalInclVat, 115);
    });

    test('rounds to the halala the same way as the database', () {
      // The database test gave 75.00 -> VAT 9.78, before VAT 65.22.
      final vat = VatBreakdown.fromInclusiveTotal(75);
      expect(vat.vat, 9.78);
      expect(vat.totalExclVat, 65.22);

      final meal = VatBreakdown.fromInclusiveTotal(24.90);
      expect(meal.vat, 3.25);
      expect(meal.totalExclVat, 21.65);
    });

    test('zero stays zero', () {
      final vat = VatBreakdown.fromInclusiveTotal(0);
      expect(vat.vat, 0);
      expect(vat.totalExclVat, 0);
    });

    test('VAT and price before VAT always add up to the total', () {
      for (var halalas = 0; halalas <= 50000; halalas += 37) {
        final vat = VatBreakdown.fromInclusiveTotal(halalas / 100);
        expect(
          ((vat.vat + vat.totalExclVat) * 100).round(),
          halalas,
          reason: 'total ${halalas / 100}',
        );
      }
    });
  });

  test('Arabic prices use ر.س and English prices use SAR', () {
    expect(SaudiFormatters.formatSar(24.9, arabic: true), '24.90 ر.س');
    expect(SaudiFormatters.formatSar(24.9), 'SAR 24.90');
    expect(SaudiFormatters.formatSarSigned(-5, arabic: true), '-5.00 ر.س');
  });

  group('RestaurantInfo', () {
    test('placeholder WhatsApp opens a wa.me chat', () {
      final uri = const RestaurantInfo().whatsappUri(arabic: false)!;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/966500000000');
    });

    test('WhatsApp numbers are normalised to 9665XXXXXXXX', () {
      for (final input in [
        '0551234567',
        '+966 55 123 4567',
        '00966551234567',
        '966-55-123-4567',
      ]) {
        expect(
          RestaurantInfo.normalizeWhatsappNumber(input),
          '966551234567',
          reason: input,
        );
      }
      expect(RestaurantInfo.normalizeWhatsappNumber('0112345678'), isNull);
      expect(RestaurantInfo.normalizeWhatsappNumber('12345'), isNull);
    });

    test('VAT numbers are 15 digits starting and ending with 3', () {
      expect(RestaurantInfo.isValidVatNumber('310123456700003'), isTrue);
      expect(RestaurantInfo.isValidVatNumber('310123456700004'), isFalse);
      expect(RestaurantInfo.isValidVatNumber('31012345670003'), isFalse);
    });

    test('only https links are opened', () {
      expect(RestaurantInfo.httpsLink('https://www.tiktok.com/@x'), isNotNull);
      expect(RestaurantInfo.httpsLink('http://instagram.com/x'), isNull);
      expect(RestaurantInfo.httpsLink('javascript:alert(1)'), isNull);
      expect(RestaurantInfo.httpsLink(''), isNull);
    });
  });

  test('a pasted Google Maps link opens directly; an address is searched', () {
    const linked = RestaurantBranch(
      id: 'b',
      nameKey: 'B',
      addressKey: '',
      phone: '',
      whatsappNumber: '',
      mapQuery: 'https://maps.app.goo.gl/abc123',
    );
    expect(linked.mapUri.toString(), 'https://maps.app.goo.gl/abc123');
    expect(restaurantBranches.first.mapUri.host, 'www.google.com');
    expect(
      restaurantBranches.first.mapUri.queryParameters['query'],
      restaurantBranches.first.mapQuery,
    );
  });

  for (final locale in const [Locale('en', 'SA'), Locale('ar', 'SA')]) {
    final l10n = AppLocalizations(locale);
    final arabic = locale.languageCode == 'ar';

    testWidgets('cart shows VAT lines at 360 px in ${locale.languageCode}', (
      tester,
    ) async {
      _setViewport(tester);
      final item = FoodItemModel.mockPopular().first;
      final cart = CartProvider()..addItem(item);
      final vat = VatBreakdown.fromInclusiveTotal(item.price);

      await tester.pumpWidget(
        _app(locale: locale, cart: cart, home: const CartScreen()),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(l10n.text('Total incl. VAT')),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text(l10n.text('VAT 15%')), findsOneWidget);
      expect(
        find.text(SaudiFormatters.formatSar(vat.vat, arabic: arabic)),
        findsOneWidget,
      );
      expect(
        find.text(SaudiFormatters.formatSar(vat.totalExclVat, arabic: arabic)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'checkout shows VAT and the VAT number at 360 px in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        final info = RestaurantInfoProvider();
        await AdminRepository.demo().saveRestaurantInfo(
          const RestaurantInfo(vatNumber: '310123456700003'),
        );
        await info.load();
        final item = FoodItemModel.mockPopular().first;
        final vat = VatBreakdown.fromInclusiveTotal(item.price);

        await tester.pumpWidget(
          _app(
            locale: locale,
            cart: CartProvider()..addItem(item),
            info: info,
            home: const CheckoutScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('310123456700003'),
          300,
          scrollable: find.byType(Scrollable).first,
        );

        expect(find.text(l10n.text('Subtotal excl. VAT')), findsOneWidget);
        expect(find.text(l10n.text('VAT 15%')), findsOneWidget);
        expect(find.text(l10n.text('Total incl. VAT')), findsOneWidget);
        expect(
          find.text(
            SaudiFormatters.formatSarSigned(
              vat.vat,
              arabic: arabic,
              arabicNumerals: arabic,
            ),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'profile shows every contact link at 360 px in ${locale.languageCode}',
      (tester) async {
        _setViewport(tester);
        await tester.pumpWidget(
          _app(locale: locale, home: const ProfileScreen()),
        );
        await tester.pumpAndSettle();
        final tiktok = find.text(l10n.text('TikTok'));
        await tester.scrollUntilVisible(
          tiktok,
          300,
          scrollable: find.byType(Scrollable).first,
        );

        expect(find.text(l10n.text('Contact & Social Media')), findsOneWidget);
        for (final label in ['WhatsApp', 'Instagram', 'Snapchat']) {
          expect(find.text(l10n.text(label)), findsWidgets, reason: label);
        }
        final mapsLabel = l10n.text('Google Maps');
        for (final branch in restaurantBranches) {
          expect(
            find.text(
              '$mapsLabel · ${l10n.text(branch.localizedName(arabic))}',
            ),
            findsOneWidget,
          );
        }

        // TikTok has no link yet, so it explains that instead of opening.
        await tester.ensureVisible(tiktok);
        await tester.pumpAndSettle();
        await tester.tap(tiktok);
        await tester.pump();
        expect(
          find.text(l10n.text('This link has not been set up yet.')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('admin saves contact links and VAT number for customers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final info = RestaurantInfoProvider();

    await tester.pumpWidget(
      _app(
        locale: const Locale('en', 'SA'),
        info: info,
        home: const AdminScreen(),
      ),
    );
    await tester.pumpAndSettle();
    // The tab bar scrolls; at large text the last tab starts off screen.
    await tester.ensureVisible(find.text('Contact & VAT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contact & VAT'));
    await tester.pumpAndSettle();

    expect(_field('WhatsApp number').controller!.text, '+966500000000');

    await tester.enterText(
      find.widgetWithText(TextFormField, 'VAT registration number'),
      '12345',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'TikTok link'),
      'tiktok.com/@sparita',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('The VAT number is 15 digits that start and end with 3.'),
      findsOneWidget,
    );
    expect(
      find.text('Enter a full link that starts with https://'),
      findsOneWidget,
    );
    expect(info.info.vatNumber, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'VAT registration number'),
      '310123456700003',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'TikTok link'),
      'https://www.tiktok.com/@sparita',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'WhatsApp number'),
      '055 123 4567',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(info.info.vatNumber, '310123456700003');
    expect(info.info.tiktokUrl, 'https://www.tiktok.com/@sparita');
    expect(info.info.whatsappNumber, '966551234567');
    expect(tester.takeException(), isNull);
  });
  // At 1.8x text the existing admin header and demo banner already fill a
  // 360 px phone, before this tab opens; that is a separate fix.
  testWidgets('admin Contact & VAT tab fits at 360 px in Arabic', (
    tester,
  ) async {
    _setViewport(tester);
    await tester.pumpWidget(
      _app(
        locale: const Locale('ar', 'SA'),
        home: const AdminScreen(),
        textScale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('التواصل والضريبة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التواصل والضريبة'));
    await tester.pumpAndSettle();

    expect(find.text('رقم واتساب'), findsOneWidget);
    // Found once: the WhatsApp field scrolls out of the list on the way down.
    final list = tester.widget<Scrollable>(
      find
          .ancestor(
            of: find.text('رقم واتساب'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.scrollUntilVisible(
      find.text('حفظ'),
      200,
      scrollable: find.byWidget(list),
    );
    expect(tester.takeException(), isNull);
  });
}

TextFormField _field(String label) =>
    find.widgetWithText(TextFormField, label).evaluate().single.widget
        as TextFormField;

void _setViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app({
  required Locale locale,
  required Widget home,
  CartProvider? cart,
  RestaurantInfoProvider? info,
  double textScale = 1.8,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CartProvider>.value(value: cart ?? CartProvider()),
      ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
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
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}
