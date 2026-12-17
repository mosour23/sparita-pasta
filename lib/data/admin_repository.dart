import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_model.dart';
import '../models/food_item_model.dart';
import '../models/order_offers.dart';
import '../models/restaurant_branch.dart';
import '../models/restaurant_info.dart';
import '../models/reservation.dart';

class AdminRepository {
  AdminRepository(this.client) : isDemo = false;

  AdminRepository.demo() : client = null, isDemo = true;

  final SupabaseClient? client;
  final bool isDemo;

  static final List<Map<String, dynamic>> _demoMenuItems =
      FoodItemModel.mockPopular().asMap().entries.map((entry) {
        final item = entry.value;
        return <String, dynamic>{
          'id': item.id,
          'category_id': item.categoryId,
          'name_en': item.name,
          'name_ar': item.nameArabic ?? '',
          'description_en': item.description,
          'description_ar': item.descriptionArabic ?? '',
          'price_sar': item.price,
          'original_price_sar': item.originalPrice,
          'image_url': item.imageUrl ?? item.imageAsset,
          'is_featured': item.isFeatured,
          'is_available': true,
          'allergen_codes': item.allergenCodes,
          'sort_order': entry.key,
        };
      }).toList();

  static final List<Map<String, dynamic>> _demoCategories = CategoryModel.mock()
      .asMap()
      .entries
      .map((entry) {
        final category = entry.value;
        return <String, dynamic>{
          'id': category.id,
          'name_en': category.name,
          'name_ar': category.nameArabic ?? '',
          'sort_order': entry.key,
          'is_active': true,
        };
      })
      .toList();

  static final List<Map<String, dynamic>> _demoBranches = restaurantBranches
      .map((branch) {
        return <String, dynamic>{
          'id': branch.id,
          'name_en': branch.nameKey,
          'name_ar': branch.nameArabic ?? '',
          'address_en': branch.addressKey,
          'address_ar': branch.addressArabic ?? '',
          'phone': branch.phone,
          'whatsapp_number': branch.whatsappNumber,
          'map_query': branch.mapQuery,
          'opening_hours_en':
              branch.openingHoursEnglish ?? 'Open daily, 2:00 PM - 3:00 AM',
          'opening_hours_ar': branch.openingHoursArabic ?? '',
          'is_active': true,
        };
      })
      .toList();

  static final Map<String, List<Map<String, dynamic>>> _demoOptionGroups = {};
  static final List<Map<String, dynamic>> _demoOrders = [];
  static final Map<String, List<Map<String, dynamic>>> _demoOrderItems = {};
  static final List<Map<String, dynamic>> _localReservations = [];
  static Map<String, dynamic> _demoOffers = const OrderOffers().toMap();
  static Map<String, dynamic> _demoRestaurantInfo = const RestaurantInfo()
      .toMap();

  SupabaseClient get _client => client!;

  Future<String?> userRole(String userId) async {
    if (isDemo) return null;
    final row = await _client
        .from('user_roles')
        .select('role')
        .eq('user_id', userId)
        .maybeSingle();
    return row?['role'] as String?;
  }

  Future<List<Map<String, dynamic>>> orders() async {
    if (isDemo) return _copyRows(_demoOrders);
    final rows = await _client
        .from('orders')
        .select(
          'id,order_number,status,fulfillment_type,customer_name,customer_phone,delivery_address,created_at,total_sar,vat_sar,vat_rate_percent',
        )
        .order('created_at', ascending: false)
        .limit(100);
    return _maps(rows);
  }

  Future<List<Map<String, dynamic>>> orderItems(String orderId) async {
    if (isDemo) return _copyRows(_demoOrderItems[orderId] ?? const []);
    final rows = await _client
        .from('order_items')
        .select(
          'id,item_name_snapshot,quantity,unit_price_sar,selected_options,instructions',
        )
        .eq('order_id', orderId);
    return _maps(rows);
  }

  Future<void> setOrderStatus(String orderId, String status) async {
    if (isDemo) {
      final index = _demoOrders.indexWhere((order) => order['id'] == orderId);
      if (index >= 0) _demoOrders[index]['status'] = status;
      return;
    }
    await _client.rpc(
      'set_order_status',
      params: {'p_order_id': orderId, 'p_new_status': status},
    );
  }

  /// Saves an order for the current Local Demo Mode session only.
  Future<void> saveDemoOrder({
    required Map<String, dynamic> order,
    required List<Map<String, dynamic>> items,
  }) async {
    if (!isDemo) {
      throw StateError('Demo orders can only be saved in Local Demo Mode.');
    }
    final id = order['id']?.toString();
    if (id == null || id.isEmpty) {
      throw ArgumentError.value(order['id'], 'order.id', 'Must not be empty.');
    }

    _demoOrders.removeWhere((existing) => existing['id'] == id);
    _demoOrders.insert(0, Map<String, dynamic>.from(order));
    _demoOrderItems[id] = _copyRows(items);
  }

  /// Demo mode: reservations kept in memory for this app session.
  /// Connected: reservations from yesterday onwards, soonest first. Staff see
  /// only their own branch; admins see every branch.
  Future<List<Map<String, dynamic>>> reservations() async {
    if (isDemo) return _copyRows(_localReservations);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final rows = await _client
        .from('reservations')
        .select(
          'id,reservation_number,branch_id,customer_name,customer_phone,reservation_date,reservation_time,guests,is_family_section,notes,status',
        )
        .gte('reservation_date', yesterday.toIso8601String().substring(0, 10))
        .order('reservation_date')
        .order('reservation_time')
        .limit(200);
    return _maps(rows);
  }

  Future<void> saveLocalReservation(Reservation reservation) async {
    _localReservations.removeWhere((row) => row['id'] == reservation.id);
    _localReservations.insert(0, reservation.toMap());
  }

  Future<void> setReservationStatus(String id, String status) async {
    if (isDemo) {
      final index = _localReservations.indexWhere((row) => row['id'] == id);
      if (index >= 0) _localReservations[index]['status'] = status;
      return;
    }
    await _client.rpc(
      'set_reservation_status',
      params: {'p_reservation_id': id, 'p_new_status': status},
    );
  }

  Future<List<Map<String, dynamic>>> categories() async {
    if (isDemo) return _copyRows(_demoCategories);
    final rows = await _client
        .from('categories')
        .select('id,name_en,name_ar,sort_order,is_active')
        .order('sort_order');
    return _maps(rows);
  }

  Future<List<Map<String, dynamic>>> menuItems() async {
    if (isDemo) return _copyRows(_demoMenuItems);
    const columns =
        'id,category_id,name_en,name_ar,description_en,description_ar,price_sar,image_url,is_featured,is_available,allergen_codes,sort_order';
    try {
      final rows = await _client
          .from('menu_items')
          .select('$columns,original_price_sar')
          .order('sort_order');
      return _maps(rows);
    } on PostgrestException catch (error) {
      // The deal price column arrives with the 20261217 migration. Until it
      // is run, the menu still loads, without deal prices.
      if (!error.message.contains('original_price_sar')) rethrow;
      final rows = await _client
          .from('menu_items')
          .select(columns)
          .order('sort_order');
      return _maps(rows);
    }
  }

  Future<void> saveMenuItem(Map<String, dynamic> values, {String? id}) async {
    if (isDemo) {
      if (id == null) {
        _demoMenuItems.add({
          ...values,
          'id': 'demo_${DateTime.now().microsecondsSinceEpoch}',
          'sort_order': _demoMenuItems.length,
        });
      } else {
        final index = _demoMenuItems.indexWhere((item) => item['id'] == id);
        if (index >= 0) {
          _demoMenuItems[index] = {..._demoMenuItems[index], ...values};
        }
      }
      return;
    }
    if (id == null) {
      await _client.from('menu_items').insert(values);
    } else {
      await _client.from('menu_items').update(values).eq('id', id);
    }
  }

  Future<void> setMenuAvailability(String id, bool available) async {
    if (isDemo) {
      final index = _demoMenuItems.indexWhere((item) => item['id'] == id);
      if (index >= 0) _demoMenuItems[index]['is_available'] = available;
      return;
    }
    await _client
        .from('menu_items')
        .update({'is_available': available})
        .eq('id', id);
  }

  Future<List<Map<String, dynamic>>> optionGroups(String itemId) async {
    if (isDemo) return _copyRows(_demoOptionGroups[itemId] ?? const []);
    final rows = await _client
        .from('option_groups')
        .select(
          'id,name_en,name_ar,selection_type,min_selections,max_selections,is_required,is_active,sort_order,option_choices(id,label_en,label_ar,price_delta_sar,is_available,sort_order)',
        )
        .eq('item_id', itemId)
        .order('sort_order');
    return _maps(rows);
  }

  Future<void> addOptionGroup(
    String itemId,
    Map<String, dynamic> values,
  ) async {
    if (isDemo) {
      final groups = _demoOptionGroups.putIfAbsent(itemId, () => []);
      groups.add({
        ...values,
        'id': 'demo_group_${DateTime.now().microsecondsSinceEpoch}',
        'item_id': itemId,
        'is_active': true,
        'sort_order': groups.length,
        'option_choices': <Map<String, dynamic>>[],
      });
      return;
    }
    await _client.from('option_groups').insert({...values, 'item_id': itemId});
  }

  Future<void> addOptionChoice(
    String groupId,
    Map<String, dynamic> values,
  ) async {
    if (isDemo) {
      for (final groups in _demoOptionGroups.values) {
        final index = groups.indexWhere((group) => group['id'] == groupId);
        if (index >= 0) {
          final choices = (groups[index]['option_choices'] as List)
              .cast<Map<String, dynamic>>();
          choices.add({
            ...values,
            'id': 'demo_choice_${DateTime.now().microsecondsSinceEpoch}',
            'group_id': groupId,
            'is_available': true,
            'sort_order': choices.length,
          });
          return;
        }
      }
      return;
    }
    await _client.from('option_choices').insert({
      ...values,
      'group_id': groupId,
    });
  }

  Future<List<Map<String, dynamic>>> branches() async {
    if (isDemo) return _copyRows(_demoBranches);
    final rows = await _client
        .from('branches')
        .select(
          'id,name_en,name_ar,address_en,address_ar,phone,whatsapp_number,map_query,opening_hours_en,opening_hours_ar,is_active',
        )
        .order('name_en');
    return _maps(rows);
  }

  Future<void> updateBranch(String id, Map<String, dynamic> values) async {
    if (isDemo) {
      final index = _demoBranches.indexWhere((branch) => branch['id'] == id);
      if (index >= 0) {
        _demoBranches[index] = {..._demoBranches[index], ...values};
      }
      return;
    }
    await _client.from('branches').update(values).eq('id', id);
  }

  /// The restaurant's contact links and VAT number, or null when the row is
  /// missing (the VAT migration has not been run yet).
  Future<Map<String, dynamic>?> restaurantInfo() async {
    if (isDemo) {
      return {..._demoRestaurantInfo, ..._demoOffers};
    }
    const contact =
        'whatsapp_number,instagram_url,snapchat_url,tiktok_url,vat_number';
    try {
      final row = await _client
          .from('restaurant_settings')
          .select(
            '$contact,delivery_fee_sar,free_delivery_min_sar,'
            'free_item_offers,meal_card_enabled,meal_card_meals',
          )
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    } on PostgrestException catch (error) {
      // The offer columns arrive with the 20261217 migration.
      if (!error.message.contains('does not exist')) rethrow;
      final row = await _client
          .from('restaurant_settings')
          .select(contact)
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    }
  }

  /// Admins only: delivery fee, free delivery, free items and meal card.
  Future<void> saveOffers(OrderOffers offers) async {
    if (isDemo) {
      _demoOffers = offers.toMap();
      return;
    }
    final rows = await _client
        .from('restaurant_settings')
        .update(offers.toMap())
        .eq('id', true)
        .select('id');
    if ((rows as List).isEmpty) {
      throw StateError(
        'The offers were not saved. Check that this account is an admin and '
        'that the offers migration has been run.',
      );
    }
  }

  /// Admins only: the database refuses changes from anyone else.
  Future<void> saveRestaurantInfo(RestaurantInfo info) async {
    if (isDemo) {
      _demoRestaurantInfo = info.toMap();
      return;
    }
    final rows = await _client
        .from('restaurant_settings')
        .update(info.toMap())
        .eq('id', true)
        .select('id');
    if ((rows as List).isEmpty) {
      throw StateError(
        'The contact settings were not saved. Check that this account is an '
        'admin and that the VAT migration has been run.',
      );
    }
  }

  /// Resets Local Demo Mode contact settings. For tests.
  static void resetDemoRestaurantInfo() {
    _demoRestaurantInfo = const RestaurantInfo().toMap();
    _demoOffers = const OrderOffers().toMap();
  }

  static List<Map<String, dynamic>> _copyRows(
    List<Map<String, dynamic>> rows,
  ) => rows.map((row) => Map<String, dynamic>.from(row)).toList();

  static List<Map<String, dynamic>> _maps(dynamic rows) => (rows as List)
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList();
}
