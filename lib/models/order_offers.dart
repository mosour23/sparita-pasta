/// The offers the admin sets in Admin -> Offers, which replaced loyalty
/// points (the owner's wish): the delivery fee, free delivery from an order
/// total, free items from an order total, and the meal card (buy N meals, get
/// the next free). Stored in the `restaurant_settings` row when Supabase is
/// connected. The database applies the same rules in `place_order`.
class OrderOffers {
  const OrderOffers({
    this.deliveryFee = 0,
    this.freeDeliveryMin = 200,
    this.freeItems = defaultFreeItems,
    this.mealCardEnabled = true,
    this.mealCardMeals = 6,
  });

  /// No offers at all: used when the database has no offer settings yet.
  static const OrderOffers none = OrderOffers(
    freeDeliveryMin: null,
    freeItems: [],
    mealCardEnabled: false,
  );

  /// The owner's notes: a Pepsi from SAR 300 and a salad from SAR 500.
  static const List<FreeItemOffer> defaultFreeItems = [
    FreeItemOffer(menuItemId: 'drink_pepsi', minOrder: 300),
    FreeItemOffer(menuItemId: 'salad_caesar', minOrder: 500),
  ];

  static const int minMealCardMeals = 2;
  static const int maxMealCardMeals = 20;
  static const int maxFreeItems = 10;

  /// Charged on delivery orders below [freeDeliveryMin].
  final double deliveryFee;

  /// Order total (before discounts) from which delivery is free, or null
  /// when there is no free delivery offer.
  final double? freeDeliveryMin;
  final List<FreeItemOffer> freeItems;
  final bool mealCardEnabled;

  /// Completed orders needed for one free meal.
  final int mealCardMeals;

  /// True when free delivery is worth showing: there is a fee to waive.
  bool get hasFreeDeliveryOffer => freeDeliveryMin != null && deliveryFee > 0;

  double deliveryFeeFor(double subtotal, {required bool delivery}) {
    if (!delivery) return 0;
    final double? min = freeDeliveryMin;
    if (min != null && subtotal >= min) return 0;
    return deliveryFee;
  }

  /// How much more to add for free delivery, or 0 when it is already free or
  /// there is no offer.
  double amountToFreeDelivery(double subtotal) {
    if (!hasFreeDeliveryOffer) return 0;
    final double missing = freeDeliveryMin! - subtotal;
    return missing > 0 ? missing : 0;
  }

  /// Every free item the order reaches, smallest order total first.
  List<FreeItemOffer> freeItemsFor(double subtotal) =>
      sortedFreeItems.where((offer) => subtotal >= offer.minOrder).toList();

  List<FreeItemOffer> get sortedFreeItems =>
      [...freeItems]..sort((a, b) => a.minOrder.compareTo(b.minOrder));

  factory OrderOffers.fromMap(Map<String, dynamic> map) {
    const fallback = OrderOffers();
    final rawItems = map['free_item_offers'];
    return OrderOffers(
      deliveryFee:
          (map['delivery_fee_sar'] as num?)?.toDouble() ?? fallback.deliveryFee,
      freeDeliveryMin: map.containsKey('free_delivery_min_sar')
          ? (map['free_delivery_min_sar'] as num?)?.toDouble()
          : fallback.freeDeliveryMin,
      freeItems: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (row) =>
                      FreeItemOffer.fromMap(Map<String, dynamic>.from(row)),
                )
                .whereType<FreeItemOffer>()
                .toList()
          : fallback.freeItems,
      mealCardEnabled:
          map['meal_card_enabled'] as bool? ?? fallback.mealCardEnabled,
      mealCardMeals:
          (map['meal_card_meals'] as num?)?.toInt() ?? fallback.mealCardMeals,
    );
  }

  Map<String, dynamic> toMap() => {
    'delivery_fee_sar': deliveryFee,
    'free_delivery_min_sar': freeDeliveryMin,
    'free_item_offers': [for (final offer in freeItems) offer.toMap()],
    'meal_card_enabled': mealCardEnabled,
    'meal_card_meals': mealCardMeals,
  };
}

/// A menu item given free once an order reaches [minOrder] SAR.
class FreeItemOffer {
  const FreeItemOffer({required this.menuItemId, required this.minOrder});

  final String menuItemId;
  final double minOrder;

  static FreeItemOffer? fromMap(Map<String, dynamic> map) {
    final String id = map['menu_item_id']?.toString() ?? '';
    final double? min = (map['min_order_sar'] as num?)?.toDouble();
    if (id.isEmpty || min == null) return null;
    return FreeItemOffer(menuItemId: id, minOrder: min);
  }

  Map<String, dynamic> toMap() => {
    'menu_item_id': menuItemId,
    'min_order_sar': minOrder,
  };
}
