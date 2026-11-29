import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets(
    'customer checkout creates an admin order and admin can update its status',
    (tester) async {
      await tester.pumpWidget(const RestaurantApp());
      await tester.pumpAndSettle();

      final item = FoodItemModel.mockPopular().first;
      final homeContext = tester.element(find.byType(HomeScreen));
      Provider.of<CartProvider>(homeContext, listen: false).addItem(item);
      await tester.pump();

      Navigator.of(tester.element(find.byType(HomeScreen)))
          .pushNamed('/checkout');
      await tester.pumpAndSettle();

      await tester.enterText(_textField('Full name'), 'Demo Customer');
      await tester.enterText(_textField('Contact phone'), '0501234567');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final checkoutScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Street and building'),
        250,
        scrollable: checkoutScrollable,
      );
      await tester.enterText(
          _textField('Street and building'), '12 Demo Street');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('District / area'),
        250,
        scrollable: checkoutScrollable,
      );
      await tester.enterText(_textField('District / area'), 'Demo District');
      await tester.pump();

      final placeOrderButton = find.textContaining('Place Order');
      await tester.scrollUntilVisible(
        placeOrderButton,
        250,
        scrollable: checkoutScrollable,
      );
      await tester.tap(placeOrderButton);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'This order is saved in this session and appears in Admin > Orders.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('DEMO-'), findsOneWidget);

      await tester.tap(find.text('Back to Home'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(HomeScreen))).pushNamed('/admin');
      await tester.pumpAndSettle();

      expect(find.textContaining('DEMO-'), findsOneWidget);
      expect(find.textContaining('Demo Customer'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);

      await tester.tap(find.textContaining('DEMO-'));
      await tester.pumpAndSettle();
      expect(find.textContaining(item.name), findsOneWidget);
      expect(
        find.textContaining('Address: 12 Demo Street'),
        findsOneWidget,
      );
      expect(find.textContaining('Area: Demo District'), findsOneWidget);
      expect(find.textContaining('Al-Nuqra Branch'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preparing').last);
      await tester.pumpAndSettle();

      final savedOrder = (await AdminRepository.demo().orders()).single;
      expect(savedOrder['status'], 'preparing');
      expect(
        tester
            .widget<DropdownButton<String>>(
              find.byType(DropdownButton<String>),
            )
            .value,
        'preparing',
      );
    },
  );
}

Finder _textField(String label) => find.widgetWithText(TextFormField, label);
