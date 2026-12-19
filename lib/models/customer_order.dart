/// The steps an order goes through, in order. "Out for delivery" is only
/// used for delivery orders.
const List<String> orderStatusSteps = [
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
];

/// Statuses that mean the restaurant is still working on the order.
const Set<String> openOrderStatuses = {
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
};

/// The steps a customer sees for an order of [fulfillmentType].
List<String> customerStepsFor(String fulfillmentType) => [
  'pending',
  'confirmed',
  'preparing',
  'ready',
  if (fulfillmentType == 'Delivery') 'out_for_delivery',
  'completed',
];

/// English name of a status as staff and customers see it. Has an Arabic
/// translation in `app_localizations.dart`.
String orderStatusName(String status) => switch (status) {
  'pending' => 'Received',
  'confirmed' => 'Confirmed',
  'preparing' => 'Preparing',
  'ready' => 'Ready',
  'out_for_delivery' => 'Out for delivery',
  'completed' => 'Completed',
  'cancelled' => 'Cancelled',
  _ => status,
};

/// What the customer sees under the current step. Has an Arabic translation.
String orderStatusHint(
  String status,
  String fulfillmentType,
) => switch (status) {
  'pending' => 'The restaurant has received your order.',
  'confirmed' => 'The restaurant has accepted your order.',
  'preparing' => 'The kitchen is preparing your order.',
  'ready' =>
    fulfillmentType == 'Delivery'
        ? 'Your order is ready and will leave soon.'
        : fulfillmentType == 'Dine-in'
        ? 'Your order is ready and is on its way to your table.'
        : fulfillmentType == 'Car Pickup'
        ? 'Your order is ready. Come to the branch and we will bring it to your car.'
        : 'Your order is ready to collect.',
  'out_for_delivery' => 'Your order is on the way.',
  'completed' => 'Enjoy your meal!',
  'cancelled' =>
    'This order was cancelled. Contact the branch if you have questions.',
  _ => '',
};

/// One dish in a customer's order.
class CustomerOrderLine {
  const CustomerOrderLine({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.optionChoiceIds = const [],
    this.optionsText = '',
    this.instructions = '',
  });

  /// Reads a row of `order_items`. Connected orders keep the chosen options
  /// as a list of objects with `choice_id`; demo orders keep their labels as
  /// text and the ids in `option_choice_ids`.
  factory CustomerOrderLine.fromMap(Map<String, dynamic> row) {
    final rawOptions = row['selected_options'];
    final ids = <String>[];
    var optionsText = '';
    if (rawOptions is List) {
      final labels = <String>[];
      for (final option in rawOptions) {
        if (option is Map) {
          final id = option['choice_id']?.toString();
          if (id != null && id.isNotEmpty) ids.add(id);
          final label = option['label_en']?.toString() ?? '';
          if (label.isNotEmpty) labels.add(label);
        } else if (option != null) {
          ids.add(option.toString());
        }
      }
      optionsText = labels.join(', ');
    } else if (rawOptions is String) {
      optionsText = rawOptions;
    }
    final rawIds = row['option_choice_ids'];
    if (ids.isEmpty && rawIds is List) {
      ids.addAll(rawIds.map((value) => value.toString()));
    }
    return CustomerOrderLine(
      menuItemId: row['menu_item_id']?.toString() ?? '',
      name: row['item_name_snapshot']?.toString() ?? '',
      quantity: (row['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: (row['unit_price_sar'] as num?)?.toDouble() ?? 0,
      optionChoiceIds: ids,
      optionsText: optionsText,
      instructions: row['instructions']?.toString() ?? '',
    );
  }

  final String menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final List<String> optionChoiceIds;
  final String optionsText;
  final String instructions;

  /// A free item the restaurant added from an offer. It is added again by
  /// itself when a new order reaches the offer, so it is never reordered.
  bool get isFreeOffer => unitPrice == 0 && name.endsWith('(free offer)');
}

/// A step the order reached, and when.
class OrderStatusEvent {
  const OrderStatusEvent(this.status, this.at);

  final String status;
  final DateTime? at;
}

/// One of the customer's own orders.
class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.fulfillmentType,
    required this.createdAt,
    required this.total,
    this.branchId = '',
    this.history = const [],
    this.lines = const [],
  });

  factory CustomerOrder.fromMap(
    Map<String, dynamic> row, {
    List<Map<String, dynamic>>? items,
  }) {
    final rawHistory = row['status_history'];
    final history = <OrderStatusEvent>[
      if (rawHistory is List)
        for (final event in rawHistory)
          if (event is Map)
            OrderStatusEvent(
              event['status']?.toString() ?? '',
              DateTime.tryParse(event['at']?.toString() ?? ''),
            ),
    ];
    final rawItems = items ?? row['order_items'];
    return CustomerOrder(
      id: row['id']?.toString() ?? '',
      orderNumber: row['order_number']?.toString() ?? '',
      status: row['status']?.toString() ?? 'pending',
      fulfillmentType: row['fulfillment_type']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      total: (row['total_sar'] as num?)?.toDouble() ?? 0,
      branchId: row['branch_id']?.toString() ?? '',
      history: history,
      lines: [
        if (rawItems is List)
          for (final line in rawItems)
            if (line is Map)
              CustomerOrderLine.fromMap(Map<String, dynamic>.from(line)),
      ],
    );
  }

  final String id;
  final String orderNumber;
  final String status;
  final String fulfillmentType;
  final DateTime createdAt;
  final double total;
  final String branchId;
  final List<OrderStatusEvent> history;
  final List<CustomerOrderLine> lines;

  bool get isOpen => openOrderStatuses.contains(status);
  bool get isCancelled => status == 'cancelled';

  /// The steps to show, and how far along the order is (index into the
  /// steps). A status the steps don't list counts as the first step.
  List<String> get steps => customerStepsFor(fulfillmentType);

  int get currentStep {
    final index = steps.indexOf(status);
    return index < 0 ? 0 : index;
  }

  /// When the order reached [status], from its history.
  DateTime? reachedAt(String status) {
    for (final event in history.reversed) {
      if (event.status == status) return event.at;
    }
    if (status == 'pending') return createdAt;
    return null;
  }

  int get itemCount => lines
      .where((line) => !line.isFreeOffer)
      .fold(0, (sum, line) => sum + line.quantity);
}
