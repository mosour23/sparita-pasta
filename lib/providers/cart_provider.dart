import 'package:flutter/foundation.dart';

import '../models/food_item_model.dart';

class CartItem {
  final FoodItemModel item;
  final List<String> selectedOptions;
  int quantity;
  String specialInstructions;

  CartItem({
    required this.item,
    List<String> selectedOptions = const [],
    this.quantity = 1,
    this.specialInstructions = '',
  }) : selectedOptions = List.unmodifiable(selectedOptions);

  String get cartKey => '${item.id}::${selectedOptions.join('|')}';

  double get selectedOptionsPrice => selectedOptions.fold<double>(
    0,
    (sum, optionId) => sum + item.optionPrice(optionId),
  );
  double get unitPrice => item.price + selectedOptionsPrice;
  double get total => unitPrice * quantity;
}

class CartProvider extends ChangeNotifier {
  final List<CartItem> _items = [];
  String _orderNotes = '';

  List<CartItem> get items => List.unmodifiable(_items);
  String get orderNotes => _orderNotes;
  double get subtotal => _items.fold(0, (sum, line) => sum + line.total);
  double get total => subtotal;
  int get itemCount => _items.fold(0, (sum, line) => sum + line.quantity);

  void addItem(FoodItemModel item, {List<String> selectedOptions = const []}) {
    final normalizedOptions = [...selectedOptions]..sort();
    final int existingIndex = _items.indexWhere(
      (line) =>
          line.item.id == item.id &&
          listEquals(line.selectedOptions, normalizedOptions),
    );
    if (existingIndex == -1) {
      _items.add(CartItem(item: item, selectedOptions: normalizedOptions));
    } else {
      _items[existingIndex].quantity++;
    }
    notifyListeners();
  }

  void removeItem(String itemId) {
    _items.removeWhere((line) => line.cartKey == itemId);
    notifyListeners();
  }

  void increaseQuantity(String itemId) {
    final CartItem? line = _findItem(itemId);
    if (line == null) return;
    line.quantity++;
    notifyListeners();
  }

  void decreaseQuantity(String itemId) {
    final CartItem? line = _findItem(itemId);
    if (line == null) return;
    if (line.quantity <= 1) {
      _items.remove(line);
    } else {
      line.quantity--;
    }
    notifyListeners();
  }

  void updateQuantity(String itemId, int quantity) {
    final int index = _items.indexWhere((line) => line.cartKey == itemId);
    if (index == -1) return;
    if (quantity <= 0) {
      _items.removeAt(index);
    } else {
      _items[index].quantity = quantity;
    }
    notifyListeners();
  }

  void updateSpecialInstructions(String itemId, String instructions) {
    final CartItem? line = _findItem(itemId);
    if (line == null) return;
    line.specialInstructions = instructions;
    notifyListeners();
  }

  void updateOrderNotes(String notes) {
    _orderNotes = notes;
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _orderNotes = '';
    notifyListeners();
  }

  CartItem? _findItem(String itemId) {
    for (final CartItem line in _items) {
      if (line.cartKey == itemId) return line;
    }
    return null;
  }
}
