/// A dish the customer can rate: it was in one of their completed orders.
/// [myStars] is null until they rate it.
class RateableDish {
  const RateableDish({
    required this.menuItemId,
    required this.name,
    this.nameArabic,
    this.imageUrl,
    this.lastOrderedAt,
    this.myStars,
    this.myComment = '',
  });

  factory RateableDish.fromMap(Map<String, dynamic> map) => RateableDish(
    menuItemId: map['menu_item_id']?.toString() ?? '',
    name: map['name_en']?.toString() ?? '',
    nameArabic: map['name_ar']?.toString(),
    imageUrl: map['image_url']?.toString(),
    lastOrderedAt: DateTime.tryParse(
      map['last_ordered_at']?.toString() ?? '',
    )?.toLocal(),
    myStars: (map['my_stars'] as num?)?.toInt(),
    myComment: map['my_comment']?.toString() ?? '',
  );

  final String menuItemId;
  final String name;
  final String? nameArabic;

  /// A bundled asset path (starts with `assets/`) or a web address.
  final String? imageUrl;
  final DateTime? lastOrderedAt;
  final int? myStars;
  final String myComment;

  bool get isRated => myStars != null;

  String localizedName(bool arabic) =>
      arabic && (nameArabic?.isNotEmpty ?? false) ? nameArabic! : name;
}

/// One customer's rating, as the admin sees it in Admin > Ratings.
class DishRating {
  const DishRating({
    required this.id,
    required this.menuItemId,
    required this.dishName,
    required this.stars,
    this.dishNameArabic,
    this.comment = '',
    this.isHidden = false,
    this.createdAt,
    this.orderNumber,
  });

  factory DishRating.fromMap(Map<String, dynamic> map) {
    final dish = map['menu_items'];
    final order = map['orders'];
    final dishMap = dish is Map ? dish : const {};
    final orderMap = order is Map ? order : const {};
    return DishRating(
      id: map['id']?.toString() ?? '',
      menuItemId: map['menu_item_id']?.toString() ?? '',
      dishName:
          dishMap['name_en']?.toString() ??
          map['dish_name']?.toString() ??
          map['menu_item_id']?.toString() ??
          '',
      dishNameArabic:
          dishMap['name_ar']?.toString() ?? map['dish_name_ar']?.toString(),
      stars: ((map['stars'] as num?)?.toInt() ?? 0).clamp(0, 5),
      comment: map['comment']?.toString() ?? '',
      isHidden: map['is_hidden'] == true,
      createdAt: DateTime.tryParse(
        (map['updated_at'] ?? map['created_at'])?.toString() ?? '',
      )?.toLocal(),
      orderNumber:
          orderMap['order_number']?.toString() ??
          map['order_number']?.toString(),
    );
  }

  final String id;
  final String menuItemId;
  final String dishName;
  final String? dishNameArabic;
  final int stars;
  final String comment;
  final bool isHidden;

  /// When the rating was last changed.
  final DateTime? createdAt;
  final String? orderNumber;

  String localizedDishName(bool arabic) =>
      arabic && (dishNameArabic?.isNotEmpty ?? false)
      ? dishNameArabic!
      : dishName;
}

/// The average stars and number of ratings shown for a dish on the menu.
class RatingSummary {
  const RatingSummary({required this.average, required this.count});

  final double average;
  final int count;
}

/// Works out each dish's average from the ratings that aren't hidden.
Map<String, RatingSummary> summarizeRatings(Iterable<DishRating> ratings) {
  final totals = <String, (int, int)>{};
  for (final rating in ratings) {
    if (rating.isHidden || rating.stars < 1) continue;
    final (sum, count) = totals[rating.menuItemId] ?? (0, 0);
    totals[rating.menuItemId] = (sum + rating.stars, count + 1);
  }
  return {
    for (final entry in totals.entries)
      entry.key: RatingSummary(
        average: (entry.value.$1 / entry.value.$2 * 10).round() / 10,
        count: entry.value.$2,
      ),
  };
}
