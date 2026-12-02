import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/screens/checkout_screen.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/screens/payment_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(
    () => SharedPreferences.setMockInitialValues({'app_language_v2': 'en'}),
  );

  testWidgets('Cash saves the order and returns Home', (tester) async {
    await _openCheckout(tester, 'Cash Customer');
    await _submitOrder(tester, paymentMethod: 'Cash', paymentLabel: 'Cash');

    expect(find.text('Demo order saved'), findsOneWidget);
    final order = await _orderForCustomer('Cash Customer');
    expect(order['payment_method'], 'Cash');
    expect(order['total_sar'], greaterThan(0));
    expect(order['status'], 'pending');
    final items = await AdminRepository.demo().orderItems(
      order['id'] as String,
    );
    expect(items, hasLength(1));
    expect(items.single['quantity'], 1);

    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    await _openAdminAndCheckOrder(tester, order);
  });

  testWidgets(
    'Visa / Mastercard opens payment, saves order, and returns Home',
    (tester) async {
      await _openCheckout(tester, 'Card Customer');
      await _submitOrder(
        tester,
        paymentMethod: 'Visa / Mastercard',
        paymentLabel: 'Cards',
      );

      expect(find.byType(PaymentScreen), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));
      final paymentViewport = find.descendant(
        of: find.byType(PaymentScreen),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getSize(paymentViewport).height, greaterThan(0));
      await tester.enterText(find.byType(TextField).at(0), '1234567890123');
      await tester.enterText(find.byType(TextField).at(1), '12/30');
      await tester.enterText(find.byType(TextField).at(2), '123');
      await tester.tap(find.text('Pay & Confirm Order'));
      await _pumpUntilFound(tester, find.text('Order confirmed'));

      expect(find.text('Order confirmed'), findsOneWidget);
      final order = await _orderForCustomer('Card Customer');
      expect(order['payment_method'], 'Visa / Mastercard');
      expect(order.containsKey('card_number'), isFalse);
      expect(order.containsKey('expiry_date'), isFalse);
      expect(order.containsKey('cvv'), isFalse);
      final items = await AdminRepository.demo().orderItems(
        order['id'] as String,
      );
      expect(items, hasLength(1));

      await tester.tap(find.text('Back to Home'));
      await tester.pumpAndSettle();
      await _openAdminAndCheckOrder(tester, order);
    },
  );
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

Future<void> _openCheckout(WidgetTester tester, String customerName) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const RestaurantApp());
  await tester.pumpAndSettle();

  final homeContext = tester.element(find.byType(HomeScreen));
  Provider.of<CartProvider>(
    homeContext,
    listen: false,
  ).addItem(FoodItemModel.mockPopular().first);
  Navigator.of(homeContext).pushNamed('/checkout');
  await tester.pumpAndSettle();
  final checkoutElement = find.byType(CheckoutScreen);
  final checkoutScroll = find.descendant(
    of: checkoutElement,
    matching: find.byType(SingleChildScrollView),
  );
  expect(tester.getSize(checkoutScroll).height, greaterThan(0));
  final scrollable = find
      .descendant(of: checkoutElement, matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(
    find.text('Collect your order from the restaurant'),
    200,
    scrollable: scrollable,
  );
  await tester.tap(find.text('Collect your order from the restaurant'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    _field('Full name'),
    200,
    scrollable: scrollable,
  );
  await tester.enterText(_field('Full name'), customerName);
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    _field('Contact phone'),
    200,
    scrollable: scrollable,
  );
  await tester.enterText(_field('Contact phone'), '0501234567');
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
}

Future<void> _submitOrder(
  WidgetTester tester, {
  required String paymentMethod,
  required String paymentLabel,
}) async {
  final checkout = find.byType(CheckoutScreen);
  final scrollable = find
      .descendant(of: checkout, matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(
    find.text(paymentLabel),
    200,
    scrollable: scrollable,
  );
  await tester.tap(find.text(paymentLabel));
  await tester.pumpAndSettle();
  final placeOrder = find.textContaining(
    paymentMethod == 'Cash' ? 'Place Order' : 'Continue to payment',
  );
  await tester.scrollUntilVisible(placeOrder, 250, scrollable: scrollable);
  await tester.tap(placeOrder);
  await tester.pumpAndSettle();
}

Future<Map<String, dynamic>> _orderForCustomer(String customerName) async {
  final orders = await AdminRepository.demo().orders();
  return orders.firstWhere((order) => order['customer_name'] == customerName);
}

Future<void> _openAdminAndCheckOrder(
  WidgetTester tester,
  Map<String, dynamic> order,
) async {
  await tester.tap(find.byTooltip('Restaurant admin'));
  await tester.pumpAndSettle();
  expect(find.text(order['order_number'] as String), findsOneWidget);
  await tester.tap(find.text(order['order_number'] as String));
  await tester.pumpAndSettle();
  expect(find.text('Payment method'), findsOneWidget);
  expect(find.text(order['payment_method'] as String), findsOneWidget);
  expect(find.textContaining('SAR'), findsWidgets);
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);
