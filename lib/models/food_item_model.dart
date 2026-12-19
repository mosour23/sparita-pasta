/// Represents a single menu item shown in the "Popular Items" vertical list.
class FoodItemModel {
  final String id;
  final String name;
  final String description;
  final String? nameArabic;
  final String? descriptionArabic;
  final String categoryId;
  final double price;

  /// The price before a deal, shown crossed out. A dish is a flash deal
  /// when this is higher than [price].
  final double? originalPrice;

  /// Average stars from customers' ratings, 0 when the dish has none.
  final double rating;

  /// How many ratings [rating] comes from. 0 for the sample menu, whose
  /// stars are examples.
  final int ratingCount;
  final bool isFeatured;

  /// Local asset path, e.g. 'assets/caesar_salad.jpg'.
  final String imageAsset;
  final String? imageUrl;
  final List<String> allergenCodes;
  final List<FoodItemOptionGroup> optionGroups;
  final bool usesManagedOptions;

  const FoodItemModel({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryId,
    required this.price,
    required this.rating,
    required this.imageAsset,
    this.ratingCount = 0,
    this.isFeatured = false,
    this.originalPrice,
    this.nameArabic,
    this.descriptionArabic,
    this.imageUrl,
    this.allergenCodes = const [],
    this.optionGroups = const [],
    this.usesManagedOptions = false,
  });

  String localizedName(bool arabic) =>
      arabic && (nameArabic?.isNotEmpty ?? false) ? nameArabic! : name;

  /// True when the dish has a lower price than before, so it is shown under
  /// Flash Deals on Home.
  bool get isDeal => (originalPrice ?? 0) > price;

  /// Whole percent saved on a deal, for example 29 for SAR 70 -> SAR 50.
  int get dealPercentOff {
    final double before = originalPrice ?? 0;
    if (before <= price || before <= 0) return 0;
    return ((before - price) / before * 100).round();
  }

  /// The same dish with new rating figures.
  FoodItemModel withRating(double average, int count) => FoodItemModel(
    id: id,
    name: name,
    description: description,
    nameArabic: nameArabic,
    descriptionArabic: descriptionArabic,
    categoryId: categoryId,
    price: price,
    originalPrice: originalPrice,
    rating: average,
    ratingCount: count,
    isFeatured: isFeatured,
    imageAsset: imageAsset,
    imageUrl: imageUrl,
    allergenCodes: allergenCodes,
    optionGroups: optionGroups,
    usesManagedOptions: usesManagedOptions,
  );

  String localizedDescription(bool arabic) =>
      arabic && (descriptionArabic?.isNotEmpty ?? false)
      ? descriptionArabic!
      : description;

  double optionPrice(String optionId) {
    for (final group in optionGroups) {
      for (final choice in group.choices) {
        if (choice.id == optionId) return choice.priceDelta;
      }
    }
    return 0;
  }

  String optionLabel(String optionId, bool arabic) {
    for (final group in optionGroups) {
      for (final choice in group.choices) {
        if (choice.id == optionId) return choice.localizedLabel(arabic);
      }
    }
    return optionId;
  }

  factory FoodItemModel.fromSupabase(Map<String, dynamic> row) {
    final rawGroups = row['option_groups'] as List? ?? const [];
    final rawAllergens = row['allergen_codes'] as List? ?? const [];
    final image = row['image_url']?.toString();
    final isBundledAsset = image?.startsWith('assets/') ?? false;
    return FoodItemModel(
      id: row['id'].toString(),
      name: row['name_en']?.toString() ?? '',
      description: row['description_en']?.toString() ?? '',
      nameArabic: row['name_ar']?.toString(),
      descriptionArabic: row['description_ar']?.toString(),
      categoryId: row['category_id']?.toString() ?? '',
      price: (row['price_sar'] as num?)?.toDouble() ?? 0,
      originalPrice: (row['original_price_sar'] as num?)?.toDouble(),
      rating: (row['rating_average'] as num?)?.toDouble() ?? 0,
      ratingCount: (row['rating_count'] as num?)?.toInt() ?? 0,
      imageAsset: isBundledAsset ? image! : '',
      imageUrl: isBundledAsset ? null : image,
      isFeatured: row['is_featured'] == true,
      allergenCodes: rawAllergens.map((value) => value.toString()).toList(),
      optionGroups: rawGroups
          .map(
            (value) => FoodItemOptionGroup.fromSupabase(
              Map<String, dynamic>.from(value as Map),
            ),
          )
          .toList(),
      usesManagedOptions: true,
    );
  }

  /// Sparita menu data backed by the supplied local brand photography.
  static List<FoodItemModel> mockPopular() => const [
    FoodItemModel(
      id: 'salad_caesar',
      name: 'Caesar Salad',
      description: 'Fresh romaine, parmesan, croutons, and Caesar dressing',
      categoryId: 'cat_appetizers',
      price: 15.00,
      rating: 4.8,
      imageAsset: 'assets/caesar_salad.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'item_2',
      name: 'Margherita',
      description: 'Tomato sauce, mozzarella, and fresh basil',
      categoryId: 'cat_pizza',
      price: 24.00,
      rating: 4.8,
      imageAsset: 'assets/margherita.jpg',
    ),
    FoodItemModel(
      id: 'item_3',
      name: 'Shanghai Chicken',
      description: 'Crispy chicken with sweet and spicy Shanghai sauce',
      categoryId: 'cat_sandwiches',
      price: 27.00,
      rating: 4.6,
      imageAsset: 'assets/shanghai_chicken.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'item_4',
      name: 'Pesto Pasta',
      description: 'Pasta tossed in aromatic basil pesto',
      categoryId: 'cat_pasta',
      price: 25.00,
      rating: 4.7,
      imageAsset: 'assets/pesto_pasta.jpg',
    ),
    FoodItemModel(
      id: 'item_5',
      name: 'Pepperoni Pizza',
      description: 'Tomato sauce, mozzarella, and spicy pepperoni',
      categoryId: 'cat_pizza',
      price: 30.00,
      rating: 4.8,
      imageAsset: 'assets/pepperoni_pizza.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'pizza_veggie',
      name: 'Veggie Pizza',
      description: 'Fresh vegetables, tomato sauce, and mozzarella',
      categoryId: 'cat_pizza',
      price: 27.00,
      rating: 4.8,
      imageAsset: 'assets/veggie_pizza.jpg',
    ),
    FoodItemModel(
      id: 'pizza_four_cheese',
      name: '4 Cheese Pizza',
      description: 'Four-cheese blend with tomato sauce',
      categoryId: 'cat_pizza',
      price: 30.00,
      rating: 4.8,
      imageAsset: 'assets/four_cheese_pizza.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'pizza_mushroom',
      name: 'Mushroom Pizza',
      description: 'Mushrooms, tomato sauce, and mozzarella',
      categoryId: 'cat_pizza',
      price: 30.00,
      rating: 4.8,
      imageAsset: 'assets/mushroom_pizza.jpg',
    ),
    FoodItemModel(
      id: 'pizza_cream_mushroom',
      name: 'Cream Mushroom Pizza',
      description: 'Creamy mushroom sauce, mozzarella, and herbs',
      categoryId: 'cat_pizza',
      price: 33.00,
      rating: 4.8,
      imageAsset: 'assets/cream_mushroom_pizza.jpg',
    ),
    FoodItemModel(
      id: 'pizza_chicken_dynamite',
      name: 'Chicken Dynamite Pizza',
      description: 'Neapolitan pizza topped with chicken dynamite',
      categoryId: 'cat_pizza',
      price: 30.00,
      rating: 4.8,
      imageAsset: 'assets/chicken_dynamite_pizza.jpg',
    ),
    FoodItemModel(
      id: 'pizza_chicken_pesto',
      name: 'Chicken Pesto Pizza',
      description: 'Neapolitan pizza topped with chicken pesto',
      categoryId: 'cat_pizza',
      price: 33.00,
      rating: 4.8,
      imageAsset: 'assets/chicken_pesto_pizza.jpg',
    ),
    FoodItemModel(
      id: 'pasta_mixed',
      name: 'Mixed Pasta',
      description:
          'A creamy mix of pasta, seasoned chicken, shrimp, and vegetables',
      categoryId: 'cat_pasta',
      price: 25.00,
      rating: 4.8,
      imageAsset: 'assets/mixed_pasta.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'pasta_signature',
      name: 'Sparita Signature Pasta',
      description: 'Sparita house pasta with signature sauce',
      categoryId: 'cat_pasta',
      price: 25.00,
      rating: 4.8,
      imageAsset: 'assets/sparita_signature_pasta.jpg',
    ),
    FoodItemModel(
      id: 'pasta_red_sauce',
      name: 'Red Sauce Pasta',
      description: 'Pasta with rich tomato red sauce',
      categoryId: 'cat_pasta',
      price: 24.00,
      rating: 4.8,
      imageAsset: 'assets/red_sauce_pasta.jpg',
    ),
    FoodItemModel(
      id: 'pasta_cheetos',
      name: 'Cheetos Pasta',
      description: 'Creamy pasta topped with crunchy spicy cheese Cheetos',
      categoryId: 'cat_pasta',
      price: 25.00,
      rating: 4.8,
      imageAsset: 'assets/cheetos_pasta.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'pasta_three_cheese',
      name: 'Three Cheese Pasta',
      description: 'Creamy pasta made with three rich cheeses',
      categoryId: 'cat_pasta',
      price: 29.00,
      rating: 4.8,
      imageAsset: 'assets/three_cheese_pasta.jpg',
    ),
    FoodItemModel(
      id: 'pasta_foil_baked',
      name: 'Foil-Baked Pasta',
      description: 'Oven-baked pasta sealed for rich flavor',
      categoryId: 'cat_pasta',
      price: 32.00,
      rating: 4.8,
      imageAsset: 'assets/foil_baked_pasta.jpg',
    ),
    FoodItemModel(
      id: 'pasta_smoked_foil_baked',
      name: 'Smoked Foil-Baked Pasta',
      description: 'Smoked oven-baked pasta with a savory finish',
      categoryId: 'cat_pasta',
      price: 34.00,
      rating: 4.8,
      imageAsset: 'assets/smoked_foil_baked_pasta.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_shrimp_fajita',
      name: 'Shrimp Fajita',
      description: 'Seasoned shrimp with fresh fajita vegetables',
      categoryId: 'cat_sandwiches',
      price: 18.00,
      rating: 4.8,
      imageAsset: 'assets/shrimp_fajita.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_dynamite_shrimp',
      name: 'Dynamite Shrimp',
      description: 'Crispy shrimp with a bold creamy sauce',
      categoryId: 'cat_sandwiches',
      price: 18.00,
      rating: 4.8,
      imageAsset: 'assets/dynamite_shrimp.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_shanghai_shrimp',
      name: 'Shanghai Shrimp',
      description: 'Seasoned shrimp with Shanghai-style flavors',
      categoryId: 'cat_sandwiches',
      price: 18.00,
      rating: 4.8,
      imageAsset: 'assets/shanghai_shrimp.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_bbq_shrimp',
      name: 'BBQ Shrimp',
      description: 'Shrimp glazed with Sparita BBQ sauce',
      categoryId: 'cat_sandwiches',
      price: 25.00,
      rating: 4.8,
      imageAsset: 'assets/bbq_shrimp.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_chicken_fajita',
      name: 'Chicken Fajita',
      description: 'Seasoned chicken with fresh fajita vegetables',
      categoryId: 'cat_sandwiches',
      price: 14.00,
      rating: 4.8,
      imageAsset: 'assets/chicken_fajita.jpg',
    ),
    FoodItemModel(
      id: 'sandwich_bbq_chicken',
      name: 'BBQ Chicken',
      description: 'Tender chicken with Sparita BBQ sauce',
      categoryId: 'cat_sandwiches',
      price: 14.00,
      rating: 4.8,
      imageAsset: 'assets/bbq_chicken.jpg',
    ),
    FoodItemModel(
      id: 'salad_chicken_pasta',
      name: 'Chicken Pasta Salad',
      description: 'Chicken and pasta with fresh salad ingredients',
      categoryId: 'cat_appetizers',
      price: 21.00,
      rating: 4.8,
      imageAsset: 'assets/chicken_pasta_salad.jpg',
    ),
    FoodItemModel(
      id: 'side_chicken_puree',
      name: 'Chicken Puree',
      description: 'Smooth chicken puree prepared Sparita-style',
      categoryId: 'cat_appetizers',
      price: 22.00,
      rating: 4.8,
      imageAsset: 'assets/chicken_puree.jpg',
    ),
    FoodItemModel(
      id: 'side_grape_leaves_fatteh',
      name: 'Grape Leaves Fatteh',
      description: 'Grape leaves with creamy fatteh toppings',
      categoryId: 'cat_appetizers',
      price: 15.00,
      rating: 4.8,
      imageAsset: 'assets/grape_leaves_fatteh.jpg',
    ),
    FoodItemModel(
      id: 'side_mac_and_cheese',
      name: 'Mac & Cheese',
      description: 'Creamy macaroni baked with rich cheese',
      categoryId: 'cat_appetizers',
      price: 24.00,
      rating: 4.8,
      imageAsset: 'assets/mac_and_cheese.jpg',
    ),
    FoodItemModel(
      id: 'side_shrimp_basket',
      name: 'Shrimp Basket',
      description: 'Crispy shrimp served in a generous basket',
      categoryId: 'cat_appetizers',
      price: 21.00,
      rating: 4.8,
      imageAsset: 'assets/shrimp_basket.jpg',
    ),
    FoodItemModel(
      id: 'side_potato_wedges',
      name: 'Potato Wedges',
      description: 'Golden seasoned potato wedges',
      categoryId: 'cat_appetizers',
      price: 7.00,
      rating: 4.8,
      imageAsset: 'assets/potato_wedges.jpg',
    ),
    FoodItemModel(
      id: 'drink_water',
      name: 'Water',
      description: 'Refreshing bottled water',
      categoryId: 'cat_drinks',
      price: 1.00,
      rating: 4.8,
      imageAsset: 'assets/water.jpg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'drink_pepsi',
      name: 'Pepsi',
      description: 'Chilled Pepsi',
      categoryId: 'cat_drinks',
      price: 3.00,
      rating: 4.8,
      imageAsset: 'assets/pepsi.svg',
      isFeatured: true,
    ),
    FoodItemModel(
      id: 'drink_7up',
      name: '7up',
      description: 'Chilled 7up',
      categoryId: 'cat_drinks',
      price: 3.00,
      rating: 4.8,
      imageAsset: 'assets/7up.svg',
    ),
    FoodItemModel(
      id: 'drink_mirinda',
      name: 'Mirinda',
      description: 'Chilled Mirinda',
      categoryId: 'cat_drinks',
      price: 3.00,
      rating: 4.8,
      imageAsset: 'assets/mirinda.jpg',
    ),
    FoodItemModel(
      id: 'drink_mountain_dew',
      name: 'Mountain Dew',
      description: 'Chilled Mountain Dew',
      categoryId: 'cat_drinks',
      price: 3.00,
      rating: 4.8,
      imageAsset: 'assets/mountain_dew.svg',
    ),
    FoodItemModel(
      id: 'drink_lipton',
      name: 'Lipton',
      description: 'Chilled Lipton iced tea',
      categoryId: 'cat_drinks',
      price: 3.00,
      rating: 4.8,
      imageAsset: 'assets/lipton.svg',
    ),
    FoodItemModel(
      id: 'appetizer_bruschetta',
      name: 'Tomato Bruschetta',
      description: 'Toasted bread topped with tomato, basil, and olive oil',
      categoryId: 'cat_appetizers',
      price: 12.00,
      rating: 4.7,
      imageAsset: '',
    ),
    FoodItemModel(
      id: 'appetizer_chicken_bites',
      name: 'Crispy Chicken Bites',
      description: 'Bite-size crispy chicken served with a dipping sauce',
      categoryId: 'cat_appetizers',
      price: 16.00,
      rating: 4.8,
      imageAsset: '',
    ),
    FoodItemModel(
      id: 'snack_loaded_potato_wedges',
      name: 'Loaded Potato Wedges',
      description: 'Seasoned potato wedges topped with melted cheese',
      categoryId: 'cat_snacks',
      price: 12.00,
      rating: 4.7,
      imageAsset: 'assets/potato_wedges.jpg',
    ),
    FoodItemModel(
      id: 'snack_crispy_shrimp_bites',
      name: 'Crispy Shrimp Bites',
      description: 'Crispy shrimp bites served with a creamy dip',
      categoryId: 'cat_snacks',
      price: 18.00,
      rating: 4.8,
      imageAsset: 'assets/shrimp_basket.jpg',
    ),
    FoodItemModel(
      id: 'sauce_creamy_alfredo',
      name: 'Creamy Alfredo Sauce',
      description: 'A rich and creamy sauce served on the side',
      categoryId: 'cat_sauces',
      price: 4.00,
      rating: 4.6,
      imageAsset: '',
    ),
    FoodItemModel(
      id: 'sauce_spicy_arrabbiata',
      name: 'Spicy Arrabbiata Sauce',
      description: 'A bold tomato and chili sauce served on the side',
      categoryId: 'cat_sauces',
      price: 4.00,
      rating: 4.6,
      imageAsset: '',
    ),
    // Boxes from the owner's September notes. Prices are a first guess:
    // confirm them with the owner (Admin -> Menu can change them).
    FoodItemModel(
      id: 'box_mystery',
      name: 'Mystery Box',
      nameArabic: 'بوكس المفاجأة',
      description:
          'A surprise selection from the chef. You find out what is inside when it arrives.',
      descriptionArabic:
          'تشكيلة مفاجئة يختارها الشيف، تكتشف محتواها عند الاستلام.',
      categoryId: 'cat_boxes',
      price: 50.00,
      originalPrice: 70.00,
      rating: 0,
      imageAsset: '',
    ),
    FoodItemModel(
      id: 'box_family',
      name: 'Family Box',
      nameArabic: 'بوكس العائلة',
      description: 'A sharing box for the whole family, picked by the chef.',
      descriptionArabic: 'بوكس للمشاركة مع العائلة كلها، يختاره الشيف.',
      categoryId: 'cat_boxes',
      price: 120.00,
      rating: 0,
      imageAsset: '',
    ),
  ];
}

class FoodItemOptionGroup {
  const FoodItemOptionGroup({
    required this.id,
    required this.name,
    required this.nameArabic,
    required this.selectionType,
    required this.minSelections,
    required this.maxSelections,
    required this.isRequired,
    required this.choices,
  });

  final String id;
  final String name;
  final String nameArabic;
  final String selectionType;
  final int minSelections;
  final int maxSelections;
  final bool isRequired;
  final List<FoodItemOptionChoice> choices;

  bool get allowsMultiple => selectionType == 'multiple';
  String localizedName(bool arabic) =>
      arabic && nameArabic.isNotEmpty ? nameArabic : name;

  factory FoodItemOptionGroup.fromSupabase(Map<String, dynamic> row) {
    final rawChoices = row['option_choices'] as List? ?? const [];
    return FoodItemOptionGroup(
      id: row['id'].toString(),
      name: row['name_en']?.toString() ?? '',
      nameArabic: row['name_ar']?.toString() ?? '',
      selectionType: row['selection_type']?.toString() ?? 'single',
      minSelections: (row['min_selections'] as num?)?.toInt() ?? 0,
      maxSelections: (row['max_selections'] as num?)?.toInt() ?? 1,
      isRequired: row['is_required'] == true,
      choices: rawChoices
          .map(
            (value) => FoodItemOptionChoice.fromSupabase(
              Map<String, dynamic>.from(value as Map),
            ),
          )
          .toList(),
    );
  }
}

class FoodItemOptionChoice {
  const FoodItemOptionChoice({
    required this.id,
    required this.label,
    required this.labelArabic,
    required this.priceDelta,
  });

  final String id;
  final String label;
  final String labelArabic;
  final double priceDelta;

  String localizedLabel(bool arabic) =>
      arabic && labelArabic.isNotEmpty ? labelArabic : label;

  factory FoodItemOptionChoice.fromSupabase(Map<String, dynamic> row) =>
      FoodItemOptionChoice(
        id: row['id'].toString(),
        label: row['label_en']?.toString() ?? '',
        labelArabic: row['label_ar']?.toString() ?? '',
        priceDelta: (row['price_delta_sar'] as num?)?.toDouble() ?? 0,
      );
}
