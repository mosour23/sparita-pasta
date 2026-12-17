/// A dining table on a branch's map. The admin sets these in Admin -> Tables;
/// customers can pick a free one when they book.
class RestaurantTable {
  const RestaurantTable({
    required this.id,
    required this.branchId,
    required this.number,
    required this.seats,
    required this.row,
    required this.column,
    this.isFamily = false,
    this.isActive = true,
  });

  /// The map is a grid of [mapRows] rows by [mapColumns] columns.
  static const int mapColumns = 6;
  static const int mapRows = 12;
  static const int maxSeats = 12;
  static const int maxNumber = 999;

  /// A booked table is taken for this long either side of the booking time.
  static const Duration bookingHold = Duration(hours: 2);

  factory RestaurantTable.fromMap(Map<String, dynamic> map) => RestaurantTable(
    id: map['id']?.toString() ?? '',
    branchId: map['branch_id']?.toString() ?? '',
    number: (map['table_number'] as num?)?.toInt() ?? 0,
    seats: (map['seats'] as num?)?.toInt() ?? 0,
    row: (map['grid_row'] as num?)?.toInt() ?? 0,
    column: (map['grid_col'] as num?)?.toInt() ?? 0,
    isFamily: map['is_family'] == true,
    isActive: map['is_active'] != false,
  );

  final String id;
  final String branchId;
  final int number;
  final int seats;

  /// Place on the map, counted from 0.
  final int row;
  final int column;
  final bool isFamily;
  final bool isActive;

  /// The values the database stores, without [id].
  Map<String, dynamic> toValues() => {
    'branch_id': branchId,
    'table_number': number,
    'seats': seats,
    'grid_row': row,
    'grid_col': column,
    'is_family': isFamily,
    'is_active': isActive,
  };

  Map<String, dynamic> toMap() => {'id': id, ...toValues()};

  /// Whether this table can take [guests] people. When [familySection] is
  /// asked for and the branch has family tables, only those count.
  bool fits({
    required int guests,
    required bool familySection,
    required bool branchHasFamilyTables,
  }) {
    if (!isActive || guests > seats) return false;
    if (familySection && branchHasFamilyTables && !isFamily) return false;
    return true;
  }
}

/// Whether two bookings at [a] and [b] are close enough to need the same
/// table at once.
bool bookingsOverlap(DateTime a, DateTime b) =>
    a.difference(b).abs() < RestaurantTable.bookingHold;
