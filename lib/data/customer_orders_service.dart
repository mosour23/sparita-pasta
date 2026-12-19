import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/customer_order.dart';
import 'admin_repository.dart';
import 'order_service.dart' show connectionProblemMessage;

/// The customer's own orders could not be loaded. [message] is English text
/// that has an Arabic translation in `app_localizations.dart`.
class CustomerOrdersException implements Exception {
  const CustomerOrdersException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads the orders this phone placed, so customers can follow them and
/// order again.
abstract class CustomerOrdersService {
  /// True in demo mode: orders stay on this phone.
  bool get isDemo;

  /// The customer's recent orders, newest first, with their dishes.
  Future<List<CustomerOrder>> myOrders();
}

/// Connected mode. Each phone has its own anonymous customer account, and
/// the database only lets it read its own orders.
class SupabaseCustomerOrdersService implements CustomerOrdersService {
  SupabaseCustomerOrdersService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

  static const _items =
      'order_items(menu_item_id,item_name_snapshot,quantity,unit_price_sar,selected_options,instructions)';
  static const _basic =
      'id,order_number,status,fulfillment_type,created_at,total_sar,branch_id';

  @override
  bool get isDemo => false;

  @override
  Future<List<CustomerOrder>> myOrders() async {
    if (!await ensureSignedIn()) {
      throw const CustomerOrdersException(connectionProblemMessage);
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const CustomerOrdersException(connectionProblemMessage);
    }
    try {
      List rows;
      try {
        // status_history arrives with the 20261219120000 migration.
        rows = await _query(userId, '$_basic,status_history,$_items');
      } on PostgrestException {
        rows = await _query(userId, '$_basic,$_items');
      }
      return rows
          .map((row) => CustomerOrder.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (_) {
      throw const CustomerOrdersException(connectionProblemMessage);
    }
  }

  // A staff member signed in on this phone can read their branch's orders
  // too, so the list asks for this account's orders only.
  Future<List> _query(String userId, String columns) => _client
      .from('orders')
      .select(columns)
      .eq('customer_id', userId)
      .order('created_at', ascending: false)
      .limit(30);
}

/// Demo mode: orders placed on this phone during this app session. Their
/// status changes when staff change it in Admin > Orders.
class DemoCustomerOrdersService implements CustomerOrdersService {
  const DemoCustomerOrdersService();

  @override
  bool get isDemo => true;

  @override
  Future<List<CustomerOrder>> myOrders() async => AdminRepository.demo()
      .demoCustomerOrders()
      .map(CustomerOrder.fromMap)
      .toList();
}
