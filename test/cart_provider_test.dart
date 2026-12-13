import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_ordering_app/models/food_item_model.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';

void main() {
  final items = FoodItemModel.mockPopular();
  final caesar = items.firstWhere((item) => item.id == 'salad_caesar');
  final margherita = items.firstWhere((item) => item.id == 'item_2');

  group('CartProvider', () {
    test('adding the same item twice increases its quantity', () {
      final cart = CartProvider()
        ..addItem(caesar)
        ..addItem(caesar);
      expect(cart.items, hasLength(1));
      expect(cart.items.single.quantity, 2);
      expect(cart.itemCount, 2);
      expect(cart.total, caesar.price * 2);
    });

    test('different options create separate lines in any order', () {
      final cart = CartProvider()
        ..addItem(margherita, selectedOptions: ['Extra cheese'])
        ..addItem(margherita)
        ..addItem(
          margherita,
          selectedOptions: ['Extra chicken', 'Extra cheese'],
        )
        ..addItem(
          margherita,
          selectedOptions: ['Extra cheese', 'Extra chicken'],
        );
      expect(cart.items, hasLength(3));
      expect(cart.itemCount, 4);
    });

    test('quantity can go up, down and to zero', () {
      final cart = CartProvider()..addItem(caesar);
      final key = cart.items.single.cartKey;

      cart.increaseQuantity(key);
      expect(cart.items.single.quantity, 2);

      cart.decreaseQuantity(key);
      expect(cart.items.single.quantity, 1);

      cart.decreaseQuantity(key);
      expect(cart.items, isEmpty);

      cart.addItem(caesar);
      cart.updateQuantity(cart.items.single.cartKey, 0);
      expect(cart.items, isEmpty);
    });

    test('totals add up across lines', () {
      final cart = CartProvider()
        ..addItem(caesar)
        ..addItem(margherita)
        ..addItem(margherita);
      expect(cart.subtotal, caesar.price + margherita.price * 2);
      expect(cart.total, cart.subtotal);
    });

    test('notes are stored and clear() empties everything', () {
      final cart = CartProvider()..addItem(caesar);
      final key = cart.items.single.cartKey;
      cart.updateSpecialInstructions(key, 'No croutons');
      cart.updateOrderNotes('Ring the bell');
      expect(cart.items.single.specialInstructions, 'No croutons');
      expect(cart.orderNotes, 'Ring the bell');

      cart.clear();
      expect(cart.items, isEmpty);
      expect(cart.orderNotes, isEmpty);
      expect(cart.total, 0);
    });

    test('removeItem removes only the matching line', () {
      final cart = CartProvider()
        ..addItem(caesar)
        ..addItem(margherita);
      cart.removeItem(cart.items.first.cartKey);
      expect(cart.items.single.item.id, margherita.id);
    });
  });
}
