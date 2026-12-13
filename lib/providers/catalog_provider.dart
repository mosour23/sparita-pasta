import 'package:flutter/material.dart';

import '../data/supabase_config.dart';
import '../models/category_model.dart';
import '../models/food_item_model.dart';

class CatalogProvider extends ChangeNotifier {
  List<CategoryModel> _categories = CategoryModel.mock();
  List<FoodItemModel> _items = FoodItemModel.mockPopular();
  bool _isUsingDemoData = true;
  bool _isLoading = false;
  Object? _loadError;

  List<CategoryModel> get categories => List.unmodifiable(_categories);
  List<FoodItemModel> get items => List.unmodifiable(_items);
  bool get isUsingDemoData => _isUsingDemoData;
  bool get isLoading => _isLoading;
  Object? get loadError => _loadError;

  Future<void> load() async {
    final client = SupabaseConfig.client;
    if (client == null) return;

    _isLoading = true;
    notifyListeners();
    try {
      final categoryRows = await client
          .from('categories')
          .select('id,name_en,name_ar,sort_order')
          .eq('is_active', true)
          .order('sort_order');
      final itemRows = await client
          .from('menu_items')
          .select(
            'id,category_id,name_en,name_ar,description_en,description_ar,price_sar,image_url,is_featured,allergen_codes,option_groups(id,name_en,name_ar,selection_type,min_selections,max_selections,is_required,option_choices(id,label_en,label_ar,price_delta_sar))',
          )
          .eq('is_available', true)
          .order('sort_order');

      _categories = (categoryRows as List)
          .map((row) => _categoryFromRow(Map<String, dynamic>.from(row as Map)))
          .toList();
      _items = (itemRows as List)
          .map(
            (row) => FoodItemModel.fromSupabase(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
      _isUsingDemoData = false;
      _loadError = null;
    } catch (error) {
      _categories = CategoryModel.mock();
      _items = FoodItemModel.mockPopular();
      _isUsingDemoData = true;
      _loadError = error;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  CategoryModel _categoryFromRow(Map<String, dynamic> row) {
    final id = row['id'].toString();
    return CategoryModel(
      id: id,
      name: row['name_en']?.toString() ?? '',
      nameArabic: row['name_ar']?.toString(),
      icon: switch (id) {
        'cat_pasta' => Icons.ramen_dining_rounded,
        'cat_pizza' => Icons.local_pizza_rounded,
        'cat_sandwiches' => Icons.lunch_dining_rounded,
        'cat_drinks' => Icons.local_drink_rounded,
        _ => Icons.restaurant_menu_rounded,
      },
    );
  }
}
