import 'package:flutter/material.dart';

/// Represents a single food category shown in the horizontal scroll row.
class CategoryModel {
  final String id;
  final String name;
  final String? nameArabic;
  final IconData icon;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
    this.nameArabic,
  });

  String localizedName(bool arabic) =>
      arabic && (nameArabic?.isNotEmpty ?? false) ? nameArabic! : name;

  /// Menu categories shown on Sparita's live menu.
  static List<CategoryModel> mock() => const [
        CategoryModel(
          id: 'cat_pasta',
          name: 'Pasta',
          icon: Icons.ramen_dining_rounded,
        ),
        CategoryModel(
          id: 'cat_pizza',
          name: 'Pizza',
          icon: Icons.local_pizza_rounded,
        ),
        CategoryModel(
          id: 'cat_sandwiches',
          name: 'Sandwiches',
          icon: Icons.lunch_dining_rounded,
        ),
        CategoryModel(
          id: 'cat_appetizers',
          name: 'Appetizers',
          icon: Icons.restaurant_menu_rounded,
        ),
        CategoryModel(
          id: 'cat_snacks',
          name: 'Snacks',
          icon: Icons.fastfood_rounded,
        ),
        CategoryModel(
          id: 'cat_sauces',
          name: 'Sauces',
          icon: Icons.local_dining_rounded,
        ),
        CategoryModel(
          id: 'cat_drinks',
          name: 'Drinks',
          icon: Icons.local_drink_rounded,
        ),
      ];
}
