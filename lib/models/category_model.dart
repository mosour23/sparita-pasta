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
      nameArabic: 'باستا',
      icon: Icons.ramen_dining_rounded,
    ),
    CategoryModel(
      id: 'cat_pizza',
      name: 'Pizza',
      nameArabic: 'بيتزا',
      icon: Icons.local_pizza_rounded,
    ),
    CategoryModel(
      id: 'cat_sandwiches',
      name: 'Sandwiches',
      nameArabic: 'ساندويتشات',
      icon: Icons.lunch_dining_rounded,
    ),
    CategoryModel(
      id: 'cat_appetizers',
      name: 'Appetizers',
      nameArabic: 'مقبلات',
      icon: Icons.restaurant_menu_rounded,
    ),
    CategoryModel(
      id: 'cat_snacks',
      name: 'Snacks',
      nameArabic: 'وجبات خفيفة',
      icon: Icons.fastfood_rounded,
    ),
    CategoryModel(
      id: 'cat_sauces',
      name: 'Sauces',
      nameArabic: 'صلصات',
      icon: Icons.local_dining_rounded,
    ),
    CategoryModel(
      id: 'cat_drinks',
      name: 'Drinks',
      nameArabic: 'مشروبات',
      icon: Icons.local_drink_rounded,
    ),
  ];
}
