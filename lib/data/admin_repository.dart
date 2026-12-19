import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_model.dart';
import '../models/dish_rating.dart';
import '../models/food_item_model.dart';
import '../models/order_offers.dart';
import '../models/restaurant_branch.dart';
import '../models/restaurant_info.dart';
import '../models/restaurant_table.dart';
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
  static final List<Map<String, dynamic>> _demoRatings = [];
  static Map<String, dynamic> _demoOffers = const OrderOffers().toMap();
  static final List<Map<String, dynamic>> _demoTables = _sampleTables();

  /// Demo dine-in switch per branch; a branch not listed takes dine-in.
  static final Map<String, bool> _demoDineIn = {};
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
    const basic =
        'id,order_number,status,fulfillment_type,customer_name,customer_phone,delivery_address,created_at,total_sar,vat_sar,vat_rate_percent';
    try {
      // Also loads what a kitchen ticket needs: car or address details,
      // notes, payment method and the branch name.
      final rows = await _client
          .from('orders')
          .select(
            '$basic,delivery_details,order_notes,payment_method,branch_id,branches(name_en,name_ar)',
          )
          .order('created_at', ascending: false)
          .limit(100);
      return _maps(rows).map(_flattenBranch).toList();
    } on PostgrestException {
      final rows = await _client
          .from('orders')
          .select(basic)
          .order('created_at', ascending: false)
          .limit(100);
      return _maps(rows);
    }
  }

  static Map<String, dynamic> _flattenBranch(Map<String, dynamic> order) {
    final branch = order.remove('branches');
    if (branch is Map) {
      order['branch_name'] ??= branch['name_en'];
      order['branch_name_ar'] ??= branch['name_ar'];
    }
    return order;
  }

  /// The dishes of one order for a kitchen ticket, with each dish's Arabic
  /// name from the menu when it still exists.
  Future<List<Map<String, dynamic>>> ticketOrderItems(String orderId) async {
    if (isDemo) {
      return _copyRows(_demoOrderItems[orderId] ?? const []).map((line) {
        final menuRow = _demoMenuItems
            .where((row) => row['id'] == line['menu_item_id'])
            .firstOrNull;
        final arabicName = menuRow?['name_ar']?.toString() ?? '';
        if (arabicName.isNotEmpty) line['item_name_ar'] ??= arabicName;
        return line;
      }).toList();
    }
    try {
      final rows = await _client
          .from('order_items')
          .select(
            'id,menu_item_id,item_name_snapshot,quantity,selected_options,instructions,menu_items(name_ar)',
          )
          .eq('order_id', orderId)
          .order('created_at');
      return _maps(rows).map((line) {
        final menu = line.remove('menu_items');
        if (menu is Map) line['item_name_ar'] = menu['name_ar'];
        return line;
      }).toList();
    } on PostgrestException {
      return orderItems(orderId);
    }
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
      if (index >= 0 && _demoOrders[index]['status'] != status) {
        final order = _demoOrders[index];
        order['status'] = status;
        order['status_history'] = [
          ...(order['status_history'] as List? ?? const []),
          {'status': status, 'at': DateTime.now().toIso8601String()},
        ];
      }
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
    _demoOrders.insert(0, {
      'status_history': [
        {
          'status': order['status'] ?? 'pending',
          'at': order['created_at'] ?? DateTime.now().toIso8601String(),
        },
      ],
      ...order,
    });
    _demoOrderItems[id] = _copyRows(items);
  }

  /// Admins: orders placed from [fromUtc] up to (not including) [toUtc],
  /// with their dishes, for Admin > Dashboard. Staff get only their branch,
  /// as the database allows. Reads in pages of 1000 and stops at [maxOrders].
  /// Demo mode returns this session's demo orders.
  Future<List<Map<String, dynamic>>> reportOrders({
    required DateTime fromUtc,
    required DateTime toUtc,
    int maxOrders = 20000,
  }) async {
    if (isDemo) {
      return demoCustomerOrders().where((order) {
        final placed = DateTime.tryParse(
          order['created_at']?.toString() ?? '',
        )?.toUtc();
        return placed != null &&
            !placed.isBefore(fromUtc) &&
            placed.isBefore(toUtc);
      }).toList();
    }
    const items =
        'order_items(menu_item_id,item_name_snapshot,quantity,unit_price_sar)';
    const basic =
        'id,created_at,status,fulfillment_type,branch_id,payment_method,total_sar,discount_sar,delivery_fee_sar';
    var columns = '$basic,vat_sar,$items';
    const pageSize = 1000;
    final all = <Map<String, dynamic>>[];
    for (var start = 0; start < maxOrders; start += pageSize) {
      List rows;
      try {
        rows = await _client
            .from('orders')
            .select(columns)
            .gte('created_at', fromUtc.toIso8601String())
            .lt('created_at', toUtc.toIso8601String())
            .order('created_at')
            .range(start, start + pageSize - 1);
      } on PostgrestException {
        // Databases before the VAT migration have no vat_sar column.
        if (columns.contains('vat_sar')) {
          columns = '$basic,$items';
          start -= pageSize;
          continue;
        }
        rethrow;
      }
      all.addAll(_maps(rows));
      if (rows.length < pageSize) break;
    }
    return all;
  }

  /// Demo mode: this session's demo orders, newest first, each with its
  /// dishes under `order_items`, as the customer's order list reads them.
  List<Map<String, dynamic>> demoCustomerOrders() => [
    for (final order in _demoOrders)
      {
        ...order,
        'order_items': _copyRows(_demoOrderItems[order['id']] ?? const []),
      },
  ];

  /// Admins only. Customers' dish ratings, newest first.
  Future<List<DishRating>> ratings() async {
    if (isDemo) {
      final rows = _copyRows(_demoRatings)
        ..sort(
          (a, b) => (b['updated_at']?.toString() ?? '').compareTo(
            a['updated_at']?.toString() ?? '',
          ),
        );
      return rows.map(DishRating.fromMap).toList();
    }
    final rows = await _client
        .from('dish_ratings')
        .select(
          'id,menu_item_id,stars,comment,is_hidden,created_at,updated_at,menu_items(name_en,name_ar),orders(order_number)',
        )
        .order('updated_at', ascending: false)
        .limit(300);
    return _maps(rows).map(DishRating.fromMap).toList();
  }

  /// Admins only. A hidden rating no longer counts toward the dish's average.
  Future<void> setRatingHidden(String id, bool hidden) async {
    if (isDemo) {
      final index = _demoRatings.indexWhere((row) => row['id'] == id);
      if (index >= 0) _demoRatings[index]['is_hidden'] = hidden;
      return;
    }
    final rows = await _client
        .from('dish_ratings')
        .update({'is_hidden': hidden})
        .eq('id', id)
        .select('id');
    if ((rows as List).isEmpty) {
      throw StateError('This rating could not be changed.');
    }
  }

  /// Demo mode: dishes from this session's demo orders that weren't
  /// cancelled, newest first, with the demo customer's rating.
  List<RateableDish> demoDishesToRate() {
    final dishes = <String, RateableDish>{};
    for (final order in _demoOrders) {
      if (order['status'] == 'cancelled') continue;
      final orderedAt = DateTime.tryParse(
        order['created_at']?.toString() ?? '',
      );
      for (final line in _demoOrderItems[order['id']] ?? const []) {
        final id = line['menu_item_id']?.toString() ?? '';
        if (id.isEmpty || dishes.containsKey(id)) continue;
        final menuRow = _demoMenuItems
            .where((row) => row['id'] == id)
            .firstOrNull;
        final rating = _demoRatings
            .where((row) => row['menu_item_id'] == id)
            .firstOrNull;
        dishes[id] = RateableDish(
          menuItemId: id,
          name:
              menuRow?['name_en']?.toString() ??
              line['item_name_snapshot']?.toString() ??
              id,
          nameArabic: menuRow?['name_ar']?.toString(),
          imageUrl: menuRow?['image_url']?.toString(),
          lastOrderedAt: orderedAt,
          myStars: (rating?['stars'] as num?)?.toInt(),
          myComment: rating?['comment']?.toString() ?? '',
        );
      }
    }
    final list = dishes.values.toList()
      ..sort(
        (a, b) => (b.lastOrderedAt ?? DateTime(2000)).compareTo(
          a.lastOrderedAt ?? DateTime(2000),
        ),
      );
    return list;
  }

  /// Demo mode: saves the demo customer's rating of a dish (one per dish).
  /// Like the database, a rating the admin hid stays hidden when changed.
  void saveDemoRating({
    required String menuItemId,
    required int stars,
    String comment = '',
  }) {
    final menuRow = _demoMenuItems
        .where((row) => row['id'] == menuItemId)
        .firstOrNull;
    final now = DateTime.now().toIso8601String();
    final index = _demoRatings.indexWhere(
      (row) => row['menu_item_id'] == menuItemId,
    );
    final orderNumber = _demoOrders
        .where(
          (order) =>
              order['status'] != 'cancelled' &&
              (_demoOrderItems[order['id']] ?? const []).any(
                (line) => line['menu_item_id'] == menuItemId,
              ),
        )
        .firstOrNull?['order_number'];
    final values = <String, dynamic>{
      'menu_item_id': menuItemId,
      'dish_name': menuRow?['name_en'] ?? menuItemId,
      'dish_name_ar': menuRow?['name_ar'],
      'stars': stars,
      'comment': comment,
      'order_number': orderNumber,
      'updated_at': now,
    };
    if (index >= 0) {
      _demoRatings[index] = {..._demoRatings[index], ...values};
    } else {
      _demoRatings.add({
        ...values,
        'id': 'demo_rating_${DateTime.now().microsecondsSinceEpoch}',
        'is_hidden': false,
        'created_at': now,
      });
    }
  }

  /// Demo mode: each dish's average from ratings that aren't hidden.
  static Map<String, RatingSummary> demoRatingSummaries() =>
      summarizeRatings(_demoRatings.map(DishRating.fromMap));

  /// True when demo customers have rated at least one dish.
  static bool get hasDemoRatings => _demoRatings.isNotEmpty;

  /// Resets Local Demo Mode ratings and orders. For tests.
  static void resetDemoRatings() {
    _demoRatings.clear();
    _demoOrders.clear();
    _demoOrderItems.clear();
  }

  /// Demo mode: reservations kept in memory for this app session.
  /// Connected: reservations from yesterday onwards, soonest first. Staff see
  /// only their own branch; admins see every branch.
  Future<List<Map<String, dynamic>>> reservations() async {
    if (isDemo) return _copyRows(_localReservations);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    const columns =
        'id,reservation_number,branch_id,customer_name,customer_phone,reservation_date,reservation_time,guests,is_family_section,notes,status';
    Future<List<Map<String, dynamic>>> load(String select) async {
      final rows = await _client
          .from('reservations')
          .select(select)
          .gte('reservation_date', yesterday.toIso8601String().substring(0, 10))
          .order('reservation_date')
          .order('reservation_time')
          .limit(200);
      return _maps(rows);
    }

    try {
      return await load('$columns,table_id,restaurant_tables(table_number)');
    } on PostgrestException catch (error) {
      // Tables arrive with the 20261217100000 migration. Until it is run,
      // bookings still load, without table numbers.
      if (!_isMissingTablesMigration(error)) rethrow;
      return load(columns);
    }
  }

  static bool _isMissingTablesMigration(PostgrestException error) {
    final message = error.message;
    return message.contains('table_id') ||
        message.contains('restaurant_tables') ||
        message.contains('booked_table_ids');
  }

  /// A branch's tables, by table number. Customers get only tables that are
  /// on; [includeInactive] is for the admin. Empty until the tables
  /// migration has been run.
  Future<List<RestaurantTable>> tables(
    String branchId, {
    bool includeInactive = false,
  }) async {
    if (isDemo) {
      return _demoTables
          .map(RestaurantTable.fromMap)
          .where(
            (table) =>
                table.branchId == branchId &&
                (includeInactive || table.isActive),
          )
          .toList()
        ..sort((a, b) => a.number.compareTo(b.number));
    }
    try {
      var query = _client
          .from('restaurant_tables')
          .select(
            'id,branch_id,table_number,seats,grid_row,grid_col,is_family,is_active',
          )
          .eq('branch_id', branchId);
      if (!includeInactive) query = query.eq('is_active', true);
      final rows = await query.order('table_number');
      return _maps(rows).map(RestaurantTable.fromMap).toList();
    } on PostgrestException catch (error) {
      if (!includeInactive && _isMissingTablesMigration(error)) {
        return const [];
      }
      rethrow;
    }
  }

  /// Whether customers can order to a table at this branch. Off until the
  /// dine-in migration has been run, because the database refuses dine-in
  /// orders without it.
  Future<bool> dineInEnabled(String branchId) async {
    if (isDemo) return _demoDineIn[branchId] ?? true;
    try {
      final row = await _client
          .from('branches')
          .select('dine_in_enabled')
          .eq('id', branchId)
          .maybeSingle();
      return row?['dine_in_enabled'] == true;
    } on PostgrestException catch (error) {
      if (_isMissingDineInMigration(error)) return false;
      rethrow;
    }
  }

  /// Admin only: switches dine-in orders on or off for a branch.
  Future<void> setDineInEnabled(String branchId, bool enabled) async {
    if (isDemo) {
      _demoDineIn[branchId] = enabled;
      return;
    }
    final rows = await _client
        .from('branches')
        .update({'dine_in_enabled': enabled})
        .eq('id', branchId)
        .select('id');
    // Row security skips the change without an error for non-admins.
    if (rows.isEmpty) {
      throw StateError('Only an admin can change dine-in for a branch.');
    }
  }

  /// The tables a customer can order to at this branch, or none when the
  /// branch takes no dine-in orders.
  Future<List<RestaurantTable>> dineInTables(String branchId) async {
    if (!await dineInEnabled(branchId)) return const [];
    return tables(branchId);
  }

  static bool _isMissingDineInMigration(PostgrestException error) =>
      error.message.contains('dine_in_enabled');

  /// Ids of the tables booked within two hours of [date] at [time]
  /// (`HH:MM`).
  Future<Set<String>> bookedTableIds({
    required String branchId,
    required DateTime date,
    required String time,
    String? exceptReservationId,
  }) async {
    if (isDemo) {
      final parts = time.split(':');
      final wanted = DateTime(
        date.year,
        date.month,
        date.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
      );
      return _localReservations
          .map(Reservation.fromMap)
          .where(
            (reservation) =>
                reservation.id != exceptReservationId &&
                reservation.branchId == branchId &&
                reservation.tableId.isNotEmpty &&
                (reservation.status == 'pending' ||
                    reservation.status == 'confirmed') &&
                bookingsOverlap(reservation.dateTime, wanted),
          )
          .map((reservation) => reservation.tableId)
          .toSet();
    }
    try {
      final rows = await _client.rpc(
        'booked_table_ids',
        params: {
          'p_branch_id': branchId,
          'p_date': _isoDate(date),
          'p_time': time,
        },
      );
      return (rows as List).map((row) => row.toString()).toSet();
    } on PostgrestException catch (error) {
      if (_isMissingTablesMigration(error)) return const {};
      rethrow;
    }
  }

  /// Admins only. Adds a table, or changes the one with [id].
  Future<void> saveTable(RestaurantTable table, {String? id}) async {
    if (isDemo) {
      if (id == null) {
        _demoTables.add({
          ...table.toValues(),
          'id': 'demo_table_${DateTime.now().microsecondsSinceEpoch}',
        });
      } else {
        final index = _demoTables.indexWhere((row) => row['id'] == id);
        if (index >= 0) _demoTables[index] = {...table.toValues(), 'id': id};
      }
      return;
    }
    if (id == null) {
      await _client.from('restaurant_tables').insert(table.toValues());
    } else {
      await _client
          .from('restaurant_tables')
          .update(table.toValues())
          .eq('id', id);
    }
  }

  /// Admins only. Bookings for the table keep their date and time but lose
  /// the table.
  Future<void> deleteTable(String id) async {
    if (isDemo) {
      _demoTables.removeWhere((row) => row['id'] == id);
      for (final row in _localReservations) {
        if (row['table_id'] == id) {
          row
            ..remove('table_id')
            ..remove('table_number');
        }
      }
      return;
    }
    await _client.from('restaurant_tables').delete().eq('id', id);
  }

  /// A sample dining room for each demo branch, so the map can be tried
  /// without a database. Tables 7 to 9 are in the family section.
  static List<Map<String, dynamic>> _sampleTables() {
    const layout = [
      // number, seats, row, column, family
      (1, 2, 0, 0, false),
      (2, 2, 0, 2, false),
      (3, 4, 0, 4, false),
      (4, 4, 1, 1, false),
      (5, 6, 1, 3, false),
      (6, 4, 1, 5, false),
      (7, 6, 3, 0, true),
      (8, 8, 3, 2, true),
      (9, 4, 3, 4, true),
    ];
    return [
      for (final branch in restaurantBranches)
        for (final (number, seats, row, column, family) in layout)
          {
            'id': '${branch.id}_table_$number',
            'branch_id': branch.id,
            'table_number': number,
            'seats': seats,
            'grid_row': row,
            'grid_col': column,
            'is_family': family,
            'is_active': true,
          },
    ];
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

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
    const basic =
        'id,name_en,name_ar,address_en,address_ar,phone,whatsapp_number,map_query,opening_hours_en,opening_hours_ar,is_active';
    try {
      // Ordering hours arrive with the 20261219120000 migration.
      final rows = await _client
          .from('branches')
          .select('$basic,weekly_hours,orders_paused')
          .order('name_en');
      return _maps(rows);
    } on PostgrestException {
      final rows = await _client
          .from('branches')
          .select(basic)
          .order('name_en');
      return _maps(rows);
    }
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
    const offers =
        'delivery_fee_sar,free_delivery_min_sar,free_item_offers,'
        'meal_card_enabled,meal_card_meals';
    // Newest first: delivery apps arrive with the 20261217100000 migration,
    // offers with 20261217000000. Older databases get fewer columns.
    const columnSets = [
      '$contact,$offers,delivery_apps',
      '$contact,$offers',
      contact,
    ];
    for (var i = 0; i < columnSets.length; i++) {
      try {
        final row = await _client
            .from('restaurant_settings')
            .select(columnSets[i])
            .maybeSingle();
        return row == null ? null : Map<String, dynamic>.from(row);
      } on PostgrestException catch (error) {
        final isLast = i == columnSets.length - 1;
        if (isLast || !error.message.contains('does not exist')) rethrow;
      }
    }
    return null;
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

  /// Resets Local Demo Mode tables and reservations. For tests.
  static void resetDemoTables() {
    _demoTables
      ..clear()
      ..addAll(_sampleTables());
    _localReservations.clear();
    _demoDineIn.clear();
  }

  static List<Map<String, dynamic>> _copyRows(
    List<Map<String, dynamic>> rows,
  ) => rows.map((row) => Map<String, dynamic>.from(row)).toList();

  static List<Map<String, dynamic>> _maps(dynamic rows) => (rows as List)
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList();
}
