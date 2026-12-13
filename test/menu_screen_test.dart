import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/screens/search_screen.dart';
import 'package:restaurant_ordering_app/widgets/popular_item_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(
    () => SharedPreferences.setMockInitialValues({'app_language_v2': 'en'}),
  );

  group('filterMenuItems', () {
    final items = FoodItemModel.mockPopular();

    test('returns everything with no query or category', () {
      expect(filterMenuItems(items), hasLength(items.length));
    });

    test('filters by category', () {
      final pizzas = filterMenuItems(items, categoryId: 'cat_pizza');
      expect(pizzas, isNotEmpty);
      expect(pizzas.every((item) => item.categoryId == 'cat_pizza'), isTrue);
    });

    test('matches names and descriptions case-insensitively', () {
      expect(
        filterMenuItems(items, query: 'MARGHERITA').map((item) => item.id),
        contains('item_2'),
      );
      expect(
        filterMenuItems(items, query: 'romaine').map((item) => item.id),
        contains('salad_caesar'),
      );
    });

    test('matches the category name', () {
      final results = filterMenuItems(
        items,
        query: 'pizza',
        categoryNames: const {'cat_pizza': 'pizza'},
      );
      expect(results.every((item) => item.categoryId == 'cat_pizza'), isTrue);
      expect(results, isNotEmpty);
    });

    test('combines query and category', () {
      expect(
        filterMenuItems(items, query: 'margherita', categoryId: 'cat_pasta'),
        isEmpty,
      );
    });
  });

  testWidgets('Menu tab lists the whole menu and can be searched', (
    tester,
  ) async {
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Menu').last);
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.text('All dishes'), findsOneWidget);

    final menuList = find.descendant(
      of: find.byType(SearchScreen),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is ListView && widget.scrollDirection == Axis.vertical,
      ),
    );
    final listView = tester.widget<ListView>(menuList);
    expect(
      listView.childrenDelegate.estimatedChildCount,
      greaterThan(5 * 2 - 1),
      reason: 'the Menu tab used to show only five featured dishes',
    );

    await tester.enterText(
      find.descendant(
        of: find.byType(SearchScreen),
        matching: find.byType(TextField),
      ),
      'zzz-not-a-dish',
    );
    await tester.pumpAndSettle();
    expect(find.text('No dishes found'), findsOneWidget);

    await tester.tap(find.text('Clear filters').last);
    await tester.pumpAndSettle();
    expect(find.text('All dishes'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SearchScreen),
        matching: find.byType(PopularItemCard),
      ),
      findsWidgets,
    );
  });
}
