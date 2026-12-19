class Reservation {
  const Reservation({
    required this.id,
    required this.date,
    required this.time,
    required this.guests,
    required this.isFamilySection,
    this.status = 'pending',
    this.customerName = '',
    this.customerPhone = '',
    this.branchId = '',
    this.reservationNumber = '',
    this.notes = '',
    this.tableId = '',
    this.tableNumber,
  });

  final String id;
  final DateTime date;

  /// 24-hour time, `HH:MM`.
  final String time;
  final int guests;
  final bool isFamilySection;
  final String status;
  final String customerName;
  final String customerPhone;
  final String branchId;

  /// The restaurant's reference, such as `RS-1A2B3C4D`. Empty in demo mode.
  final String reservationNumber;
  final String notes;

  /// The table picked on the map, or empty when the restaurant chooses.
  final String tableId;
  final int? tableNumber;

  /// The booking's date and time together.
  DateTime get dateTime {
    final parts = time.split(':');
    return DateTime(
      date.year,
      date.month,
      date.day,
      parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0,
      parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  /// Reads a demo row (`date`, `time`) or a Supabase row
  /// (`reservation_date`, `reservation_time`).
  factory Reservation.fromMap(Map<String, dynamic> map) {
    final rawTime = (map['time'] ?? map['reservation_time'])?.toString() ?? '';
    final timeParts = rawTime.split(':');
    return Reservation(
      id: map['id']?.toString() ?? '',
      date:
          DateTime.tryParse(
            (map['date'] ?? map['reservation_date'])?.toString() ?? '',
          ) ??
          DateTime(1970),
      time: timeParts.length >= 2 ? '${timeParts[0]}:${timeParts[1]}' : rawTime,
      guests: (map['guests'] as num?)?.toInt() ?? 0,
      isFamilySection: map['is_family_section'] == true,
      status: map['status']?.toString() ?? 'pending',
      customerName: map['customer_name']?.toString() ?? '',
      customerPhone: map['customer_phone']?.toString() ?? '',
      branchId: map['branch_id']?.toString() ?? '',
      reservationNumber: map['reservation_number']?.toString() ?? '',
      notes: map['notes']?.toString() ?? '',
      tableId: map['table_id']?.toString() ?? '',
      // Demo rows keep the number; Supabase rows bring it from the table.
      tableNumber:
          (map['table_number'] as num?)?.toInt() ??
          ((map['restaurant_tables'] is Map)
              ? ((map['restaurant_tables'] as Map)['table_number'] as num?)
                    ?.toInt()
              : null),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.toIso8601String(),
    'time': time,
    'guests': guests,
    'is_family_section': isFamilySection,
    'status': status,
    'customer_name': customerName,
    'customer_phone': customerPhone,
    'branch_id': branchId,
    'reservation_number': reservationNumber,
    'notes': notes,
    if (tableId.isNotEmpty) 'table_id': tableId,
    if (tableNumber != null) 'table_number': tableNumber,
  };
}
