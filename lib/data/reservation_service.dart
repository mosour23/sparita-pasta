import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/reservation.dart';
import 'order_service.dart' show connectionProblemMessage;

/// A reservation that could not be sent. [message] is English text that has
/// an Arabic translation in `app_localizations.dart`.
class ReservationSubmissionException implements Exception {
  const ReservationSubmissionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sends table reservations to the restaurant. Only exists when Supabase is
/// connected.
abstract class ReservationService {
  /// Returns the restaurant's reservation number, such as `RS-1A2B3C4D`.
  /// Throws [ReservationSubmissionException] when it is not accepted.
  Future<String> createReservation(Reservation reservation);
}

class SupabaseReservationService implements ReservationService {
  SupabaseReservationService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

  @override
  Future<String> createReservation(Reservation reservation) async {
    if (!await ensureSignedIn()) {
      throw const ReservationSubmissionException(connectionProblemMessage);
    }
    try {
      final result = await _client.rpc(
        'create_reservation',
        params: buildCreateReservationParams(reservation),
      );
      return (result as Map)['reservation_number']?.toString() ?? '';
    } catch (error) {
      throw ReservationSubmissionException(reservationErrorMessage(error));
    }
  }
}

/// Builds the values `create_reservation` expects.
Map<String, dynamic> buildCreateReservationParams(Reservation reservation) {
  final date = reservation.date;
  return {
    'p_branch_id': reservation.branchId,
    'p_customer_name': reservation.customerName,
    'p_customer_phone': reservation.customerPhone,
    'p_reservation_date':
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}',
    'p_reservation_time': reservation.time,
    'p_guests': reservation.guests,
    'p_is_family_section': reservation.isFamilySection,
    'p_notes': reservation.notes,
    // Sent only when a table was picked, so bookings without one still work
    // on a database that has not had the tables migration.
    if (reservation.tableId.isNotEmpty) 'p_table_id': reservation.tableId,
  };
}

/// Turns a database error into a message the customer can act on.
String reservationErrorMessage(Object error) {
  final detail = error is PostgrestException ? error.message : '';
  if (detail.contains('already passed')) {
    return 'That time has already passed. Choose a later time.';
  }
  if (detail.contains('3 upcoming reservations')) {
    return 'You already have 3 upcoming reservations. Please contact the restaurant to change one.';
  }
  if (detail.contains('Branch not available')) {
    return 'This branch is not taking reservations right now. Please choose another branch.';
  }
  if (detail.contains('Table already booked')) {
    return 'That table was just booked for this time. Please choose another table.';
  }
  if (detail.contains('Table too small')) {
    return 'That table is too small for your party. Please choose a bigger table.';
  }
  if (detail.contains('Table not available')) {
    return 'That table is not available. Please choose another table.';
  }
  if (detail.contains('Sign-in required') || error is AuthException) {
    return connectionProblemMessage;
  }
  if (error is PostgrestException) {
    return 'The restaurant could not accept this reservation. Please check your details and try again.';
  }
  return connectionProblemMessage;
}
