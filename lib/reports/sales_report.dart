/// Sales figures for Admin > Dashboard, worked out on the phone from the
/// orders the admin can read.
///
/// A report is described by a [ReportQuery] (dates, branch, order type and
/// how to group). Queries turn into plain maps with [ReportQuery.toMap], so a
/// later update could let the owner type a question and have a service
/// answer with a query, without changing how reports are made.
library;

import '../models/branch_hours.dart';

/// One dish line of an order, for reports.
class ReportItem {
  const ReportItem({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.lineTotal,
  });

  factory ReportItem.fromMap(Map<String, dynamic> row) {
    final quantity = (row['quantity'] as num?)?.toInt() ?? 1;
    final unit = (row['unit_price_sar'] as num?)?.toDouble() ?? 0;
    return ReportItem(
      menuItemId: row['menu_item_id']?.toString() ?? '',
      name: row['item_name_snapshot']?.toString() ?? '',
      quantity: quantity,
      lineTotal: (row['line_total_sar'] as num?)?.toDouble() ?? unit * quantity,
    );
  }

  final String menuItemId;
  final String name;
  final int quantity;
  final double lineTotal;

  /// The key dishes are grouped by: the menu id, or the name for a dish
  /// that has since been deleted from the menu.
  String get dishKey => menuItemId.isNotEmpty ? menuItemId : 'name:$name';
}

/// One order, for reports.
class ReportOrder {
  const ReportOrder({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.fulfillmentType,
    required this.branchId,
    required this.paymentMethod,
    required this.total,
    this.vat = 0,
    this.discount = 0,
    this.deliveryFee = 0,
    this.items = const [],
  });

  factory ReportOrder.fromMap(Map<String, dynamic> row) {
    final rawItems = row['order_items'];
    return ReportOrder(
      id: row['id']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(row['created_at']?.toString() ?? '')?.toUtc() ??
          DateTime.utc(1970),
      status: row['status']?.toString() ?? 'pending',
      fulfillmentType: row['fulfillment_type']?.toString() ?? '',
      branchId: row['branch_id']?.toString() ?? '',
      paymentMethod: row['payment_method']?.toString() ?? '',
      total: (row['total_sar'] as num?)?.toDouble() ?? 0,
      vat: (row['vat_sar'] as num?)?.toDouble() ?? 0,
      discount: (row['discount_sar'] as num?)?.toDouble() ?? 0,
      deliveryFee: (row['delivery_fee_sar'] as num?)?.toDouble() ?? 0,
      items: [
        if (rawItems is List)
          for (final item in rawItems)
            if (item is Map)
              ReportItem.fromMap(Map<String, dynamic>.from(item)),
      ],
    );
  }

  final String id;
  final DateTime createdAt;
  final String status;
  final String fulfillmentType;
  final String branchId;
  final String paymentMethod;
  final double total;
  final double vat;
  final double discount;
  final double deliveryFee;
  final List<ReportItem> items;

  bool get isCancelled => status == 'cancelled';

  /// The Saudi wall clock time the order was placed.
  DateTime get saudiTime => saudiWallClock(createdAt);
}

/// How a report's rows are grouped.
enum ReportGrouping {
  day,
  week,
  month,
  hourOfDay,
  weekday,
  dish,
  branch,
  orderType,
  paymentMethod,
  status,
}

/// English names for the grouping menu. Have Arabic translations.
const Map<ReportGrouping, String> reportGroupingNames = {
  ReportGrouping.day: 'Day',
  ReportGrouping.week: 'Week',
  ReportGrouping.month: 'Month',
  ReportGrouping.hourOfDay: 'Hour of the day',
  ReportGrouping.weekday: 'Day of the week',
  ReportGrouping.dish: 'Dish',
  ReportGrouping.branch: 'Branch',
  ReportGrouping.orderType: 'Order type',
  ReportGrouping.paymentMethod: 'Payment method',
  ReportGrouping.status: 'Status',
};

/// A Saudi calendar date (no time).
DateTime saudiDate(int year, int month, int day) =>
    DateTime.utc(year, month, day);

/// Today's Saudi date at [now].
DateTime saudiToday(DateTime now) {
  final local = saudiWallClock(now);
  return DateTime.utc(local.year, local.month, local.day);
}

/// The moment a Saudi date starts, in UTC.
DateTime startOfSaudiDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).subtract(saudiUtcOffset);

/// What a report covers and how it is grouped.
class ReportQuery {
  const ReportQuery({
    required this.from,
    required this.to,
    this.branchId,
    this.orderType,
    this.groupBy = ReportGrouping.day,
  });

  factory ReportQuery.fromMap(Map<String, dynamic> map) {
    DateTime parse(Object? value, DateTime fallback) {
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      return parsed == null
          ? fallback
          : DateTime.utc(parsed.year, parsed.month, parsed.day);
    }

    final today = saudiToday(DateTime.now());
    final group = ReportGrouping.values
        .where((value) => value.name == map['group_by'])
        .firstOrNull;
    final branch = map['branch_id']?.toString();
    final type = map['order_type']?.toString();
    return ReportQuery(
      from: parse(map['from'], today),
      to: parse(map['to'], today),
      branchId: branch == null || branch.isEmpty ? null : branch,
      orderType: type == null || type.isEmpty ? null : type,
      groupBy: group ?? ReportGrouping.day,
    );
  }

  /// First Saudi date included.
  final DateTime from;

  /// Last Saudi date included.
  final DateTime to;

  /// Null for every branch.
  final String? branchId;

  /// Null for every order type.
  final String? orderType;
  final ReportGrouping groupBy;

  /// The moment the report starts, in UTC.
  DateTime get startUtc => startOfSaudiDay(from);

  /// The moment just after the report ends, in UTC.
  DateTime get endUtc => startOfSaudiDay(to.add(const Duration(days: 1)));

  ReportQuery copyWith({
    DateTime? from,
    DateTime? to,
    String? Function()? branchId,
    String? Function()? orderType,
    ReportGrouping? groupBy,
  }) => ReportQuery(
    from: from ?? this.from,
    to: to ?? this.to,
    branchId: branchId == null ? this.branchId : branchId(),
    orderType: orderType == null ? this.orderType : orderType(),
    groupBy: groupBy ?? this.groupBy,
  );

  Map<String, dynamic> toMap() => {
    'from': _dateText(from),
    'to': _dateText(to),
    'branch_id': branchId,
    'order_type': orderType,
    'group_by': groupBy.name,
  };

  /// Whether [order] is inside this report's dates, branch and type.
  bool includes(ReportOrder order) =>
      !order.createdAt.isBefore(startUtc) &&
      order.createdAt.isBefore(endUtc) &&
      (branchId == null || order.branchId == branchId) &&
      (orderType == null || order.fulfillmentType == orderType);
}

String _dateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// One row of a report.
class ReportRow {
  ReportRow(this.key);

  /// What the row is for: a date such as "2026-12-19", an hour "14", a
  /// weekday "sun", a dish id, a branch id, an order type, and so on.
  final String key;

  /// A name to show when the key isn't enough, such as a deleted dish's.
  String fallbackName = '';

  /// Orders that weren't cancelled.
  int orders = 0;

  /// Sales of orders that weren't cancelled, VAT included. For a dish, the
  /// price of that dish across those orders.
  double sales = 0;

  /// Dishes sold (quantities), free offer items left out.
  int dishes = 0;

  /// Cancelled orders.
  int cancelled = 0;

  double get averageOrder => orders == 0 ? 0 : sales / orders;
}

/// A finished report.
class ReportResult {
  const ReportResult({
    required this.query,
    required this.rows,
    required this.orders,
    required this.sales,
    required this.dishes,
    required this.cancelled,
    required this.vat,
    required this.discounts,
    required this.deliveryFees,
  });

  final ReportQuery query;
  final List<ReportRow> rows;
  final int orders;
  final double sales;
  final int dishes;
  final int cancelled;
  final double vat;
  final double discounts;
  final double deliveryFees;

  double get averageOrder => orders == 0 ? 0 : sales / orders;

  double get maxRowSales =>
      rows.fold(0, (max, row) => row.sales > max ? row.sales : max);
}

bool _isFreeOffer(ReportItem item) =>
    item.lineTotal == 0 && item.name.endsWith('(free offer)');

/// Works out [query] from [orders]. Sales count every order that wasn't
/// cancelled, whatever its status.
ReportResult runReport(List<ReportOrder> orders, ReportQuery query) {
  final rows = <String, ReportRow>{};
  var count = 0;
  var cancelled = 0;
  var dishes = 0;
  double sales = 0, vat = 0, discounts = 0, deliveryFees = 0;

  ReportRow row(String key) => rows.putIfAbsent(key, () => ReportRow(key));

  for (final order in orders) {
    if (!query.includes(order)) continue;
    if (order.isCancelled) {
      cancelled++;
    } else {
      count++;
      sales += order.total;
      vat += order.vat;
      discounts += order.discount;
      deliveryFees += order.deliveryFee;
    }
    final paidItems = order.items.where((item) => !_isFreeOffer(item));
    final itemCount = paidItems.fold(0, (sum, item) => sum + item.quantity);
    if (!order.isCancelled) dishes += itemCount;

    if (query.groupBy == ReportGrouping.dish) {
      if (order.isCancelled) continue;
      final seen = <String>{};
      for (final item in paidItems) {
        final dishRow = row(item.dishKey);
        if (dishRow.fallbackName.isEmpty) dishRow.fallbackName = item.name;
        dishRow.dishes += item.quantity;
        dishRow.sales += item.lineTotal;
        if (seen.add(item.dishKey)) dishRow.orders++;
      }
      continue;
    }

    final groupRow = row(_groupKey(order, query.groupBy));
    if (order.isCancelled) {
      groupRow.cancelled++;
    } else {
      groupRow.orders++;
      groupRow.sales += order.total;
      groupRow.dishes += itemCount;
    }
  }

  final sorted = rows.values.toList()..sort(_rowOrder(query.groupBy));
  return ReportResult(
    query: query,
    rows: sorted,
    orders: count,
    sales: sales,
    dishes: dishes,
    cancelled: cancelled,
    vat: vat,
    discounts: discounts,
    deliveryFees: deliveryFees,
  );
}

String _groupKey(ReportOrder order, ReportGrouping grouping) {
  final local = order.saudiTime;
  final date = DateTime.utc(local.year, local.month, local.day);
  return switch (grouping) {
    ReportGrouping.day => _dateText(date),
    // Saudi weeks start on Sunday.
    ReportGrouping.week => _dateText(
      date.subtract(Duration(days: date.weekday % 7)),
    ),
    ReportGrouping.month =>
      '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}',
    ReportGrouping.hourOfDay => local.hour.toString().padLeft(2, '0'),
    ReportGrouping.weekday => weekdayKeys[local.weekday - 1],
    ReportGrouping.branch => order.branchId,
    ReportGrouping.orderType => order.fulfillmentType,
    ReportGrouping.paymentMethod => order.paymentMethod,
    ReportGrouping.status => order.status,
    ReportGrouping.dish => '',
  };
}

int Function(ReportRow, ReportRow) _rowOrder(ReportGrouping grouping) {
  switch (grouping) {
    case ReportGrouping.day:
    case ReportGrouping.week:
    case ReportGrouping.month:
    case ReportGrouping.hourOfDay:
      return (a, b) => a.key.compareTo(b.key);
    case ReportGrouping.weekday:
      return (a, b) => saudiWeekOrder
          .indexOf(a.key)
          .compareTo(saudiWeekOrder.indexOf(b.key));
    case ReportGrouping.dish:
    case ReportGrouping.branch:
    case ReportGrouping.orderType:
    case ReportGrouping.paymentMethod:
    case ReportGrouping.status:
      return (a, b) {
        final bySales = b.sales.compareTo(a.sales);
        if (bySales != 0) return bySales;
        return (b.orders + b.cancelled).compareTo(a.orders + a.cancelled);
      };
  }
}

/// A report as comma separated text that pastes into Excel or Google
/// Sheets. [label] names each row.
String reportToCsv(
  ReportResult result, {
  required String Function(ReportRow row) label,
  required List<String> headers,
}) {
  String cell(String value) {
    final needsQuotes =
        value.contains(',') || value.contains('"') || value.contains('\n');
    final escaped = value.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }

  final lines = <String>[headers.map(cell).join(',')];
  for (final row in result.rows) {
    lines.add(
      [
        label(row),
        '${row.orders}',
        row.sales.toStringAsFixed(2),
        row.averageOrder.toStringAsFixed(2),
        '${row.dishes}',
        '${row.cancelled}',
      ].map(cell).join(','),
    );
  }
  return lines.join('\n');
}

/// The figures at the top of Admin > Dashboard.
class DashboardSummary {
  const DashboardSummary({
    required this.todaySales,
    required this.todayOrders,
    required this.yesterdaySales,
    required this.yesterdayOrders,
    required this.yesterdaySoFarSales,
    required this.openOrders,
    required this.weekSales,
    required this.monthSales,
    required this.topDishes,
    required this.busyHours,
    required this.orderTypes,
  });

  final double todaySales;
  final int todayOrders;
  final double yesterdaySales;
  final int yesterdayOrders;

  /// Yesterday's sales up to this time of day, to compare with today so far.
  final double yesterdaySoFarSales;

  /// Orders the restaurant is still working on.
  final int openOrders;

  /// The last 7 days, today included.
  final double weekSales;

  /// This calendar month so far.
  final double monthSales;

  /// The last 7 days, best selling first (5 at most).
  final List<ReportRow> topDishes;

  /// The last 7 days: orders in each hour of the day (index 0 is midnight).
  final List<int> busyHours;

  /// The last 30 days, by order type.
  final List<ReportRow> orderTypes;

  double get todayAverage => todayOrders == 0 ? 0 : todaySales / todayOrders;

  int get busiestHour {
    var best = -1;
    var bestCount = 0;
    for (var hour = 0; hour < busyHours.length; hour++) {
      if (busyHours[hour] > bestCount) {
        best = hour;
        bestCount = busyHours[hour];
      }
    }
    return best;
  }
}

/// Works out the dashboard figures at [now] from the last 30 days of orders
/// (or more).
DashboardSummary summarizeDashboard(List<ReportOrder> orders, DateTime now) {
  final today = saudiToday(now);
  final yesterday = today.subtract(const Duration(days: 1));
  final weekStart = today.subtract(const Duration(days: 6));
  final monthStart = DateTime.utc(today.year, today.month);
  final todayResult = runReport(orders, ReportQuery(from: today, to: today));
  final yesterdayResult = runReport(
    orders,
    ReportQuery(from: yesterday, to: yesterday),
  );
  final week = ReportQuery(from: weekStart, to: today);
  final weekResult = runReport(orders, week);
  final monthResult = runReport(
    orders,
    ReportQuery(from: monthStart, to: today),
  );
  final dishes = runReport(orders, week.copyWith(groupBy: ReportGrouping.dish));
  final hours = runReport(
    orders,
    week.copyWith(groupBy: ReportGrouping.hourOfDay),
  );
  final busy = List<int>.filled(24, 0);
  for (final row in hours.rows) {
    final hour = int.tryParse(row.key);
    if (hour != null && hour >= 0 && hour < 24) busy[hour] = row.orders;
  }
  final types = runReport(
    orders,
    ReportQuery(
      from: today.subtract(const Duration(days: 29)),
      to: today,
      groupBy: ReportGrouping.orderType,
    ),
  );
  final yesterdaySoFar = startOfSaudiDay(yesterday);
  final sameTimeYesterday = now.toUtc().subtract(const Duration(days: 1));
  final yesterdaySoFarSales = orders
      .where(
        (order) =>
            !order.isCancelled &&
            !order.createdAt.isBefore(yesterdaySoFar) &&
            !order.createdAt.isAfter(sameTimeYesterday),
      )
      .fold(0.0, (sum, order) => sum + order.total);
  final open = orders.where(
    (order) => const {
      'pending',
      'confirmed',
      'preparing',
      'ready',
      'out_for_delivery',
    }.contains(order.status),
  );
  return DashboardSummary(
    todaySales: todayResult.sales,
    todayOrders: todayResult.orders,
    yesterdaySales: yesterdayResult.sales,
    yesterdayOrders: yesterdayResult.orders,
    yesterdaySoFarSales: yesterdaySoFarSales,
    openOrders: open.length,
    weekSales: weekResult.sales,
    monthSales: monthResult.sales,
    topDishes: dishes.rows.take(5).toList(),
    busyHours: busy,
    orderTypes: types.rows.where((row) => row.orders > 0).toList(),
  );
}

/// Orders for the demo dashboard: about 30 days of made up orders, so the
/// owner can see what the dashboard looks like before real orders arrive.
/// The same [now] always gives the same orders.
List<ReportOrder> sampleReportOrders(
  DateTime now, {
  required List<({String id, String name, double price})> dishes,
  required List<String> branchIds,
}) {
  if (dishes.isEmpty || branchIds.isEmpty) return const [];
  const types = ['Delivery', 'Personal Pickup', 'Car Pickup', 'Dine-in'];
  const payments = ['Cash', 'Mada', 'Apple Pay', 'Visa / Mastercard'];
  // Busier in the evening, as the restaurant opens at 2 PM.
  const hourWeights = [
    6,
    3,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    3,
    4,
    5,
    6,
    8,
    10,
    12,
    11,
    9,
    8,
  ];
  final orders = <ReportOrder>[];
  final today = saudiToday(now);
  var seed = today.year * 400 + today.month * 31 + today.day;
  int next(int max) {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return max <= 0 ? 0 : seed % max;
  }

  final totalWeight = hourWeights.fold(0, (sum, value) => sum + value);
  for (var dayOffset = 29; dayOffset >= 0; dayOffset--) {
    final date = today.subtract(Duration(days: dayOffset));
    final weekend =
        date.weekday == DateTime.thursday || date.weekday == DateTime.friday;
    final count = 8 + next(8) + (weekend ? 6 : 0);
    for (var index = 0; index < count; index++) {
      var pick = next(totalWeight);
      var hour = 0;
      while (pick >= hourWeights[hour]) {
        pick -= hourWeights[hour];
        hour++;
      }
      final placed = startOfSaudiDay(
        date,
      ).add(Duration(hours: hour, minutes: next(60)));
      if (placed.isAfter(now)) continue;
      final items = <ReportItem>[];
      final lines = 1 + next(3);
      for (var line = 0; line < lines; line++) {
        final dish = dishes[next(dishes.length)];
        final quantity = 1 + next(2);
        items.add(
          ReportItem(
            menuItemId: dish.id,
            name: dish.name,
            quantity: quantity,
            lineTotal: dish.price * quantity,
          ),
        );
      }
      final type = types[next(types.length)];
      final fee = type == 'Delivery' ? 15.0 : 0.0;
      final total = items.fold(0.0, (sum, item) => sum + item.lineTotal) + fee;
      final roll = next(100);
      final isToday = dayOffset == 0;
      final status = roll < 4
          ? 'cancelled'
          : isToday && roll < 30
          ? 'preparing'
          : 'completed';
      orders.add(
        ReportOrder(
          id: 'sample_${dayOffset}_$index',
          createdAt: placed,
          status: status,
          fulfillmentType: type,
          branchId: branchIds[next(branchIds.length)],
          paymentMethod: payments[next(payments.length)],
          total: total,
          vat: total * 15 / 115,
          deliveryFee: fee,
          items: items,
        ),
      );
    }
  }
  return orders;
}
