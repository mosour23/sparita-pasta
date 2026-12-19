import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/cart_provider.dart';

/// An order the restaurant has received, with the totals the database worked
/// out. These totals are the ones to show the customer.
class PlacedOrder {
  const PlacedOrder({
    required this.id,
    required this.orderNumber,
    required this.subtotal,
    required this.discount,
    required this.total,
    this.deliveryFee = 0,
  });

  factory PlacedOrder.fromMap(Map<String, dynamic> map) => PlacedOrder(
    id: map['id']?.toString() ?? '',
    orderNumber: map['order_number']?.toString() ?? '',
    subtotal: (map['subtotal_sar'] as num?)?.toDouble() ?? 0,
    discount: (map['discount_sar'] as num?)?.toDouble() ?? 0,
    total: (map['total_sar'] as num?)?.toDouble() ?? 0,
    deliveryFee: (map['delivery_fee_sar'] as num?)?.toDouble() ?? 0,
  );

  final String id;
  final String orderNumber;
  final double subtotal;
  final double discount;
  final double total;
  final double deliveryFee;
}

/// An order that could not be sent. [message] is English text that has an
/// Arabic translation in `app_localizations.dart`.
class OrderSubmissionException implements Exception {
  const OrderSubmissionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sends orders to the restaurant. Only exists when Supabase is connected.
abstract class OrderService {
  /// Throws [OrderSubmissionException] when the order is not accepted.
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params);
}

class SupabaseOrderService implements OrderService {
  SupabaseOrderService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

  @override
  Future<PlacedOrder> placeOrder(Map<String, dynamic> params) async {
    if (!await ensureSignedIn()) {
      throw const OrderSubmissionException(connectionProblemMessage);
    }
    try {
      final result = await _client.rpc('place_order', params: params);
      return PlacedOrder.fromMap(Map<String, dynamic>.from(result as Map));
    } catch (error) {
      throw OrderSubmissionException(orderErrorMessage(error));
    }
  }
}

const connectionProblemMessage =
    'We could not reach the restaurant. Check your internet connection and try again.';

const dineInUnavailableMessage =
    'This branch is not taking dine-in orders right now. Please choose pickup or delivery.';

const tableUnavailableMessage =
    'That table is not taking orders right now. Please choose another table.';

/// Turns a database error into a message the customer can act on.
String orderErrorMessage(Object error) {
  final detail = error is PostgrestException
      ? error.message
      : error is AuthException
      ? error.message
      : '';
  if (detail.contains('Too many orders')) {
    return 'You have placed several orders in a short time. Please wait a few minutes and try again.';
  }
  if (detail.contains('Menu item not available') ||
      detail.contains('Option not available') ||
      detail.contains('Check the')) {
    return 'Something in your cart is no longer available. Please review your cart and try again.';
  }
  if (detail.contains('Dine-in not available')) {
    return dineInUnavailableMessage;
  }
  if (detail.contains('Table not available')) {
    return tableUnavailableMessage;
  }
  if (detail.contains('Branch not available') ||
      detail.contains('Branch closed')) {
    return 'This branch is not taking orders right now. Please choose another branch.';
  }
  if (detail.contains('Not enough meal stamps') ||
      detail.contains('Not enough loyalty points') ||
      detail.contains('Invalid reward')) {
    return 'Your meal card has changed. Please check your free meal and try again.';
  }
  if (detail.contains('Sign-in required') || error is AuthException) {
    return connectionProblemMessage;
  }
  if (error is PostgrestException) {
    return 'The restaurant could not accept this order. Please check your details and try again.';
  }
  return connectionProblemMessage;
}

/// Builds the values `place_order` expects. Only item ids, quantities, chosen
/// options and notes are sent; the database looks up every price itself.
Map<String, dynamic> buildPlaceOrderParams({
  required String branchId,
  required String fulfillmentType,
  required String customerName,
  required String customerPhone,
  required List<CartItem> items,
  required String paymentMethod,
  String? deliveryAddress,
  Map<String, dynamic> deliveryDetails = const {},
  String orderNotes = '',
  String? rewardCode,
}) => {
  'p_branch_id': branchId,
  'p_fulfillment_type': fulfillmentType,
  'p_customer_name': customerName,
  'p_customer_phone': customerPhone,
  'p_items': [
    for (final line in items)
      {
        'menu_item_id': line.item.id,
        'quantity': line.quantity,
        'option_choice_ids': [
          if (line.item.usesManagedOptions) ...line.selectedOptions,
        ],
        'instructions': line.specialInstructions.trim(),
      },
  ],
  'p_payment_method': paymentMethod,
  'p_delivery_address': deliveryAddress,
  'p_delivery_details': deliveryDetails,
  'p_order_notes': orderNotes,
  'p_reward_code': rewardCode,
};
