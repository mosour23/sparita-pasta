import '../utils/saudi_formatters.dart';

/// One dish on a kitchen ticket.
class KitchenTicketLine {
  const KitchenTicketLine({
    required this.quantity,
    required this.name,
    this.options = '',
    this.instructions = '',
  });

  final int quantity;
  final String name;

  /// Chosen options, such as "Large, Extra cheese".
  final String options;

  /// The customer's note for this dish, such as "No onions".
  final String instructions;
}

/// Everything the kitchen needs to cook an order, in the language chosen for
/// the printer. Prices are left off on purpose: the kitchen cooks, it doesn't
/// take payment. The total and payment method are shown once at the bottom
/// for the person who hands the order over.
class KitchenTicket {
  const KitchenTicket({
    required this.arabic,
    required this.orderNumber,
    required this.orderType,
    required this.createdAt,
    required this.lines,
    this.branchName = '',
    this.customerName = '',
    this.customerPhone = '',
    this.tableNumber = '',
    this.address = '',
    this.carDetails = '',
    this.orderNotes = '',
    this.paymentMethod = '',
    this.total,
    this.isReprint = false,
    this.isTest = false,
  });

  /// Builds a ticket from an order row and its item rows, as returned by
  /// `AdminRepository.orders()` and `AdminRepository.ticketOrderItems()`.
  /// Works with live Supabase rows and with Local Demo Mode rows.
  factory KitchenTicket.fromOrder(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> items, {
    required bool arabic,
    bool isReprint = false,
  }) {
    final details = order['delivery_details'] is Map
        ? Map<String, dynamic>.from(order['delivery_details'] as Map)
        : const <String, dynamic>{};
    String detail(String key) => details[key]?.toString().trim() ?? '';

    final fulfillment =
        order['fulfillment_type']?.toString().trim().isNotEmpty == true
        ? order['fulfillment_type'].toString().trim()
        : detail('method');
    final tableNumber = detail('table_number').isNotEmpty
        ? detail('table_number')
        : order['table_number']?.toString().trim() ?? '';
    final address = fulfillment == 'Delivery'
        ? [
            if (detail('address').isNotEmpty) detail('address'),
            if (detail('area').isNotEmpty) detail('area'),
          ].join(', ')
        : '';
    final car = fulfillment == 'Car Pickup'
        ? [
            detail('car_type'),
            detail('car_color'),
            detail('license_plate'),
          ].where((part) => part.isNotEmpty).join(' · ')
        : '';
    final branchName = arabic
        ? _firstNonEmpty([order['branch_name_ar'], order['branch_name']])
        : _firstNonEmpty([order['branch_name'], order['branch_name_ar']]);

    return KitchenTicket(
      arabic: arabic,
      orderNumber: _firstNonEmpty([
        order['order_number'],
        order['id']?.toString().substring(
          0,
          order['id'].toString().length.clamp(0, 8),
        ),
      ]),
      orderType: fulfillment,
      createdAt:
          DateTime.tryParse(order['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      branchName: branchName,
      customerName: order['customer_name']?.toString().trim() ?? '',
      customerPhone: order['customer_phone']?.toString().trim() ?? '',
      tableNumber: tableNumber,
      address: address.isNotEmpty
          ? address
          : (fulfillment == 'Delivery'
                ? order['delivery_address']?.toString().trim() ?? ''
                : ''),
      carDetails: car,
      orderNotes: order['order_notes']?.toString().trim() ?? '',
      paymentMethod: order['payment_method']?.toString().trim() ?? '',
      total: (order['total_sar'] as num?)?.toDouble(),
      isReprint: isReprint,
      lines: [
        for (final item in items)
          KitchenTicketLine(
            quantity: (item['quantity'] as num?)?.toInt() ?? 1,
            name: arabic
                ? _firstNonEmpty([
                    item['item_name_ar'],
                    item['item_name_snapshot'],
                  ])
                : _firstNonEmpty([
                    item['item_name_snapshot'],
                    item['item_name_ar'],
                  ]),
            options: optionsText(item['selected_options'], arabic: arabic),
            instructions: item['instructions']?.toString().trim() ?? '',
          ),
      ],
    );
  }

  /// A short sample ticket for the "Print test ticket" button.
  factory KitchenTicket.test({required bool arabic}) => KitchenTicket(
    arabic: arabic,
    orderNumber: 'TEST',
    orderType: 'Personal Pickup',
    createdAt: DateTime.now(),
    customerName: arabic ? 'تجربة الطابعة' : 'Printer test',
    isTest: true,
    lines: [
      KitchenTicketLine(
        quantity: 2,
        name: arabic ? 'سباغيتي بولونيز' : 'Spaghetti Bolognese',
        options: arabic ? 'كبير، جبن إضافي' : 'Large, Extra cheese',
        instructions: arabic ? 'بدون بصل' : 'No onions',
      ),
      KitchenTicketLine(quantity: 1, name: arabic ? 'بيبسي' : 'Pepsi'),
    ],
  );

  final bool arabic;
  final String orderNumber;

  /// 'Delivery', 'Personal Pickup', 'Car Pickup' or 'Dine-in'.
  final String orderType;
  final DateTime createdAt;
  final List<KitchenTicketLine> lines;
  final String branchName;
  final String customerName;
  final String customerPhone;
  final String tableNumber;
  final String address;
  final String carDetails;
  final String orderNotes;
  final String paymentMethod;
  final double? total;
  final bool isReprint;
  final bool isTest;

  /// Text for a label on the ticket, in the ticket's language.
  String label(String english) =>
      arabic ? _ticketArabic[english] ?? english : english;

  /// The big order type banner, such as "DELIVERY" or "TABLE 5".
  String get orderTypeBanner {
    if (tableNumber.isNotEmpty) {
      return arabic ? 'طاولة $tableNumber' : 'TABLE $tableNumber';
    }
    final text = label(orderType.isEmpty ? 'Order' : orderType);
    return arabic ? text : text.toUpperCase();
  }

  /// Date and time the order came in, such as "2026-12-19 14:05".
  String get dateText {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${createdAt.year}-${two(createdAt.month)}-${two(createdAt.day)} '
        '${two(createdAt.hour)}:${two(createdAt.minute)}';
  }

  String get totalText =>
      total == null ? '' : SaudiFormatters.formatSar(total!, arabic: arabic);

  String get paymentText => paymentMethod.isEmpty ? '' : label(paymentMethod);

  int get dishCount => lines.fold(0, (sum, line) => sum + line.quantity);

  /// Turns stored options into one line. Live orders keep a list of choices
  /// with English and Arabic labels; demo orders keep ready-made text.
  static String optionsText(dynamic raw, {required bool arabic}) {
    if (raw == null) return '';
    if (raw is String) return raw.trim();
    if (raw is List) {
      return raw
          .map((choice) {
            if (choice is Map) {
              final english = choice['label_en']?.toString().trim() ?? '';
              final arabicLabel = choice['label_ar']?.toString().trim() ?? '';
              return arabic && arabicLabel.isNotEmpty ? arabicLabel : english;
            }
            return choice?.toString().trim() ?? '';
          })
          .where((label) => label.isNotEmpty)
          .join(arabic ? '، ' : ', ');
    }
    return raw.toString().trim();
  }

  static String _firstNonEmpty(List<Object?> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return '';
  }
}

const Map<String, String> _ticketArabic = {
  'Order': 'طلب',
  'Delivery': 'توصيل',
  'Personal Pickup': 'استلام من الفرع',
  'Car Pickup': 'استلام من السيارة',
  'Dine-in': 'محلي',
  'Kitchen ticket': 'تذكرة المطبخ',
  'Order #': 'طلب رقم',
  'Branch': 'الفرع',
  'Customer': 'العميل',
  'Phone': 'الجوال',
  'Address': 'العنوان',
  'Car': 'السيارة',
  'Order notes': 'ملاحظات الطلب',
  'Payment': 'الدفع',
  'Total': 'الإجمالي',
  'Cash': 'نقدًا',
  'Card at handoff': 'بطاقة عند الاستلام',
  'Dishes': 'الأطباق',
  'REPRINT': 'إعادة طباعة',
  'TEST PRINT: the printer is working': 'طباعة تجريبية: الطابعة تعمل',
};
