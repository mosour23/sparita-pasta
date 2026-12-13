class Reservation {
  const Reservation({
    required this.id,
    required this.date,
    required this.time,
    required this.guests,
    required this.isFamilySection,
    this.status = 'pending',
  });

  final String id;
  final DateTime date;
  final String time;
  final int guests;
  final bool isFamilySection;
  final String status;

  factory Reservation.fromMap(Map<String, dynamic> map) => Reservation(
    id: map['id']?.toString() ?? '',
    date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime(1970),
    time: map['time']?.toString() ?? '',
    guests: (map['guests'] as num?)?.toInt() ?? 0,
    isFamilySection: map['is_family_section'] == true,
    status: map['status']?.toString() ?? 'pending',
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.toIso8601String(),
    'time': time,
    'guests': guests,
    'is_family_section': isFamilySection,
    'status': status,
  };
}
