import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';

Widget _checkout(CartProvider cart) => MultiProvider(
  providers: [
    ChangeNotifierProvider<CartProvider>.value(value: cart),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider(create: (_) => BranchProvider()),
  ],
  child: MaterialApp(
    locale: const Locale('en', 'SA'),
    supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    theme: AppTheme.light,
    home: const CheckoutScreen(),
  ),
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('empty cart shows a friendly empty state', (tester) async {
    await tester.pumpWidget(_checkout(CartProvider()));
    await tester.pumpAndSettle();

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Browse Menu'), findsOneWidget);
    expect(find.text('Place Order'), findsNothing);
  });

  testWidgets('invalid phone is rejected and a message explains why', (
    tester,
  ) async {
    final cart = CartProvider()..addItem(FoodItemModel.mockPopular().first);
    await tester.pumpWidget(_checkout(cart));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Collect your order from the restaurant'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_field('Full name'));
    await tester.enterText(_field('Full name'), 'Sara');
    await tester.enterText(_field('Contact phone'), '12345');
    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a Saudi mobile number like 05XXXXXXXX.'),
      findsOneWidget,
    );
    expect(find.text('Please check the highlighted fields.'), findsOneWidget);
    expect(cart.items, hasLength(1), reason: 'order must not be placed');

    // After the first submit, errors clear as the customer fixes them.
    await tester.enterText(_field('Contact phone'), '0501234567');
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a Saudi mobile number like 05XXXXXXXX.'),
      findsNothing,
    );
  });

  testWidgets('order summary is shown before the form', (tester) async {
    final cart = CartProvider()..addItem(FoodItemModel.mockPopular().first);
    await tester.pumpWidget(_checkout(cart));
    await tester.pumpAndSettle();

    final summaryTop = tester.getTopLeft(find.text('Order summary')).dy;
    final contactTop = tester
        .getTopLeft(find.text('Contact details', skipOffstage: false))
        .dy;
    expect(summaryTop, lessThan(contactTop));
    expect(find.text('Caesar Salad'), findsOneWidget);
  });
}
