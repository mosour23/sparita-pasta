import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/data/order_service.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';

/// Stands in for the database so the connected checkout can be tested.
class _FakeOrderService implements OrderService {
  _FakeOrderService({this.error});

  final OrderSubmissionException? error;
  final List<Map<String, dynamic>> received = [];

  @override
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params) async {
    received.add(params);
    if (error != null) throw error!;
    return const PlacedOrder(
      id: 'order-uuid',
      orderNumber: 'SP-TEST1234',
      subtotal: 15,
      discount: 0,
      total: 15,
    );
  }
}

const _sizeGroup = FoodItemOptionGroup(
  id: 'group-size',
  name: 'Size',
  nameArabic: 'الحجم',
  selectionType: 'single',
  minSelections: 1,
  maxSelections: 1,
  isRequired: true,
  choices: [
    FoodItemOptionChoice(
      id: 'choice-large',
      label: 'Large',
      labelArabic: 'كبير',
      priceDelta: 6,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  tearDown(() => SupabaseConfig.debugOrderServiceOverride = null);

  group('buildPlaceOrderParams', () {
    test('sends items, options and notes but never prices', () {
      const managed = FoodItemModel(
        id: 'item_2',
        name: 'Margherita',
        description: '',
        categoryId: 'cat_pizza',
        price: 24,
        rating: 0,
        imageAsset: '',
        optionGroups: [_sizeGroup],
        usesManagedOptions: true,
      );
      final demoItem = FoodItemModel.mockPopular().first;

      final params = buildPlaceOrderParams(
        branchId: 'al_nuqra',
        fulfillmentType: 'Delivery',
        customerName: 'Ali',
        customerPhone: '0551234567',
        items: [
          CartItem(
            item: managed,
            selectedOptions: const ['choice-large'],
            quantity: 2,
            specialInstructions: '  Well done  ',
          ),
          CartItem(item: demoItem, selectedOptions: const ['demo-option']),
        ],
        paymentMethod: 'Cash',
        deliveryAddress: '12 Street, Al-Nuqra',
        deliveryDetails: const {'area': 'Al-Nuqra'},
        orderNotes: 'Ring twice',
      );

      expect(params['p_branch_id'], 'al_nuqra');
      expect(params['p_fulfillment_type'], 'Delivery');
      expect(params['p_payment_method'], 'Cash');
      expect(params['p_delivery_address'], '12 Street, Al-Nuqra');
      expect(params['p_delivery_details'], {'area': 'Al-Nuqra'});
      expect(params['p_order_notes'], 'Ring twice');
      expect(params['p_items'], [
        {
          'menu_item_id': 'item_2',
          'quantity': 2,
          'option_choice_ids': ['choice-large'],
          'instructions': 'Well done',
        },
        {
          'menu_item_id': demoItem.id,
          'quantity': 1,
          'option_choice_ids': <String>[],
          'instructions': '',
        },
      ]);
      expect(params.toString(), isNot(contains('price')));
    });
  });

  group('orderErrorMessage', () {
    PostgrestException dbError(String message) =>
        PostgrestException(message: message);

    test('explains each database refusal in plain words', () {
      expect(
        orderErrorMessage(
          dbError('Too many orders. Please wait a few minutes.'),
        ),
        contains('several orders in a short time'),
      );
      expect(
        orderErrorMessage(dbError('Menu item not available: item_9')),
        contains('no longer available'),
      );
      expect(
        orderErrorMessage(dbError('Check the "Size" choices for Margherita')),
        contains('no longer available'),
      );
      expect(
        orderErrorMessage(dbError('Branch not available')),
        contains('choose another branch'),
      );
      expect(
        orderErrorMessage(dbError('Customer name required')),
        contains('check your details'),
      );
      expect(
        orderErrorMessage(Exception('SocketException: offline')),
        connectionProblemMessage,
      );
    });

    test('every message has an Arabic translation', () {
      const arabic = AppLocalizations(Locale('ar'));
      final messages = {
        connectionProblemMessage,
        for (final detail in [
          'Too many orders',
          'Menu item not available',
          'Branch not available',
          'Customer name required',
        ])
          orderErrorMessage(dbError(detail)),
      };
      for (final message in messages) {
        expect(arabic.text(message), isNot(message), reason: message);
      }
    });
  });

  Future<void> fillCheckout(WidgetTester tester) async {
    final item = FoodItemModel.mockPopular().first;
    Provider.of<CartProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    ).addItem(item);
    await tester.pump();
    Navigator.of(
      tester.element(find.byType(HomeScreen)),
    ).pushNamed('/checkout');
    await tester.pumpAndSettle();

    await tester.enterText(_textField('Full name'), 'Live Customer');
    await tester.enterText(_textField('Contact phone'), '0551234567');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Street and building'),
      250,
      scrollable: scrollable,
    );
    await tester.enterText(_textField('Street and building'), '12 Live Street');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('District / area'),
      250,
      scrollable: scrollable,
    );
    await tester.enterText(_textField('District / area'), 'Al-Nuqra');
    await tester.pump();
  }

  Future<void> placeOrder(WidgetTester tester) async {
    final button = find.textContaining('Place Order');
    await tester.scrollUntilVisible(
      button,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('connected checkout sends the order to the restaurant', (
    tester,
  ) async {
    final service = _FakeOrderService();
    SupabaseConfig.debugOrderServiceOverride = service;
    final demoOrdersBefore = (await AdminRepository.demo().orders()).length;

    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();
    await fillCheckout(tester);

    expect(
      find.textContaining('Your order is sent to the restaurant'),
      findsOneWidget,
    );
    expect(find.text('Rewards and promo code'), findsNothing);
    expect(find.text('Online payment demo'), findsNothing);

    await placeOrder(tester);

    final params = service.received.single;
    expect(params['p_customer_name'], 'Live Customer');
    expect(params['p_customer_phone'], '0551234567');
    expect(params['p_delivery_address'], '12 Live Street, Al-Nuqra');
    expect(params['p_payment_method'], 'Cash');
    expect((params['p_items'] as List).single['menu_item_id'], 'salad_caesar');

    expect(find.text('Order confirmed'), findsOneWidget);
    expect(
      find.text(
        'Your order was sent to the restaurant. Pay when you receive it.',
      ),
      findsOneWidget,
    );
    expect(find.text('Order number'), findsOneWidget);
    expect(find.text('SP-TEST1234'), findsOneWidget);
    expect(find.textContaining('Demo'), findsNothing);

    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    final cart = Provider.of<CartProvider>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    );
    expect(cart.items, isEmpty);
    expect(
      (await AdminRepository.demo().orders()).length,
      demoOrdersBefore,
      reason: 'a real order must not also be saved as a demo order',
    );
  });

  testWidgets('a refused order keeps the cart and explains why', (
    tester,
  ) async {
    SupabaseConfig.debugOrderServiceOverride = _FakeOrderService(
      error: OrderSubmissionException(
        orderErrorMessage(
          const PostgrestException(message: 'Branch not available'),
        ),
      ),
    );

    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();
    await fillCheckout(tester);
    await placeOrder(tester);

    expect(find.text('Order confirmed'), findsNothing);
    expect(
      find.text(
        'This branch is not taking orders right now. Please choose another branch.',
      ),
      findsOneWidget,
    );
    // Still on the checkout screen, with the cart kept for another try.
    expect(find.textContaining('Place Order'), findsOneWidget);
    final cart = Provider.of<CartProvider>(
      tester.element(find.byType(HomeScreen, skipOffstage: false)),
      listen: false,
    );
    expect(cart.items, hasLength(1));
  });
}

Finder _textField(String label) => find.widgetWithText(TextFormField, label);
