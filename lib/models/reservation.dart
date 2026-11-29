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

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'time': time,
        'guests': guests,
        'is_family_section': isFamilySection,
        'status': status,
      };
}
