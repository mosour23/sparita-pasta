import '../models/customer_order.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';

/// What happened when a past order was added to the cart again.
class ReorderResult {
  const ReorderResult({required this.addedCount, required this.skipped});

  /// Dishes added (counting quantities).
  final int addedCount;

  /// Names of dishes that could not be added, because they are no longer on
  /// the menu or their choices changed.
  final List<String> skipped;
}

/// Adds the dishes of [order] to [cart] at today's menu prices. Dishes that
/// are no longer available, or whose chosen options no longer exist, are
/// skipped. Free offer items are left out, because a new order gets them by
/// itself when it reaches the offer.
ReorderResult reorderInto(
  CartProvider cart,
  List<FoodItemModel> menu,
  CustomerOrder order,
) {
  final byId = {for (final item in menu) item.id: item};
  var added = 0;
  final skipped = <String>[];
  for (final line in order.lines) {
    if (line.isFreeOffer) continue;
    final item = byId[line.menuItemId];
    if (item == null || !_optionsStillValid(item, line.optionChoiceIds)) {
      skipped.add(line.name);
      continue;
    }
    final quantity = line.quantity.clamp(1, 50);
    cart.addLine(
      item,
      selectedOptions: line.optionChoiceIds,
      quantity: quantity,
      specialInstructions: line.instructions,
    );
    added += quantity;
  }
  return ReorderResult(addedCount: added, skipped: skipped);
}

bool _optionsStillValid(FoodItemModel item, List<String> choiceIds) {
  final known = <String>{
    for (final group in item.optionGroups)
      for (final choice in group.choices) choice.id,
  };
  if (!choiceIds.every(known.contains)) return false;
  for (final group in item.optionGroups) {
    final chosen = group.choices
        .where((choice) => choiceIds.contains(choice.id))
        .length;
    final minimum = group.isRequired && group.minSelections < 1
        ? 1
        : group.minSelections;
    if (chosen < minimum || chosen > group.maxSelections) return false;
  }
  return true;
}
