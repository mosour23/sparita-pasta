import 'package:flutter/material.dart';

@immutable
class Reservation {
  const Reservation({
    required this.id,
    required this.date,
    required this.time,
    required this.guests,
    required this.isFamilySection,
    this.status = 'Pending',
  });

  final String id;
  final DateTime date;
  final String time;
  final int guests;
  final bool isFamilySection;
  final String status;

  Reservation copyWith({String? status}) => Reservation(
        id: id,
        date: date,
        time: time,
        guests: guests,
        isFamilySection: isFamilySection,
        status: status ?? this.status,
      );
}
