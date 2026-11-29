import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/widgets/food_item_options_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('soft drinks do not show food extras or allergen warnings', (
    tester,
  ) async {
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HomeScreen));
    final pepsi = FoodItemModel.mockPopular().singleWhere(
      (item) => item.id == 'drink_pepsi',
    );
    final sheet = showFoodItemOptionsSheet(context, pepsi);
    await tester.pumpAndSettle();

    expect(find.text('Optional extras'), findsNothing);
    expect(find.text('Extra cheese'), findsNothing);
    expect(
      find.text(
        'Sample options for this demo. Availability and extra prices must be confirmed by the restaurant.',
      ),
      findsNothing,
    );
    expect(
      find.text('Allergen information is not available yet.'),
      findsNothing,
    );
    expect(
      find.text(
        'Please contact the restaurant directly before ordering if you have an allergy.',
      ),
      findsNothing,
    );
    expect(find.textContaining('Add to Cart'), findsOneWidget);

    await tester.tap(find.textContaining('Add to Cart'));
    await tester.pumpAndSettle();
    await sheet;

    final cart = Provider.of<CartProvider>(context, listen: false);
    expect(cart.items, hasLength(1));
    expect(cart.items.single.selectedOptions, isEmpty);
    expect(cart.items.single.total, pepsi.price);
  });

  testWidgets('dish sheet keeps its primary action above the bottom inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(432, 936);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 32);
    tester.view.viewPadding = const FakeViewPadding(bottom: 32);

    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HomeScreen));
    final sheet = showFoodItemOptionsSheet(
      context,
      FoodItemModel.mockPopular().first,
    );
    await tester.pumpAndSettle();

    final addToCartButton = find.ancestor(
      of: find.textContaining('Add to Cart'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(addToCartButton, findsOneWidget);
    expect(
      tester.getRect(addToCartButton).bottom,
      lessThanOrEqualTo(tester.view.physicalSize.height - 32),
    );

    await tester.tapAt(const Offset(10, 100));
    await tester.pumpAndSettle();
    await sheet;
  });

  testWidgets('Home has a dedicated icon that opens Restaurant admin', (
    tester,
  ) async {
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Restaurant admin'));
    await tester.pumpAndSettle();

    expect(find.text('Restaurant admin'), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('Orders'), findsOneWidget);
  });
}
