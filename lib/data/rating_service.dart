import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/dish_rating.dart';
import 'admin_repository.dart';
import 'order_service.dart' show connectionProblemMessage;

/// A rating that could not be saved. [message] is English text that has an
/// Arabic translation in `app_localizations.dart`.
class RatingSubmissionException implements Exception {
  const RatingSubmissionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lets customers rate dishes they ordered.
abstract class RatingService {
  /// True in demo mode: ratings stay on this phone.
  bool get isDemo;

  /// Dishes from the customer's completed orders, newest first, with the
  /// customer's own rating where they gave one.
  Future<List<RateableDish>> dishesToRate();

  /// Adds or changes the customer's rating of a dish. Throws
  /// [RatingSubmissionException] when it is not accepted.
  Future<void> rateDish(String menuItemId, int stars, {String comment = ''});
}

/// Connected mode: the database checks that the dish was in a completed
/// order and keeps one rating per customer per dish.
class SupabaseRatingService implements RatingService {
  SupabaseRatingService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

  @override
  bool get isDemo => false;

  @override
  Future<List<RateableDish>> dishesToRate() async {
    if (!await ensureSignedIn()) {
      throw const RatingSubmissionException(connectionProblemMessage);
    }
    try {
      final rows = await _client.rpc('my_dishes_to_rate');
      return (rows as List)
          .map((row) => RateableDish.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (error) {
      throw RatingSubmissionException(ratingErrorMessage(error));
    }
  }

  @override
  Future<void> rateDish(
    String menuItemId,
    int stars, {
    String comment = '',
  }) async {
    if (!await ensureSignedIn()) {
      throw const RatingSubmissionException(connectionProblemMessage);
    }
    try {
      await _client.rpc(
        'rate_dish',
        params: {
          'p_menu_item_id': menuItemId,
          'p_stars': stars,
          'p_comment': comment.trim(),
        },
      );
    } catch (error) {
      throw RatingSubmissionException(ratingErrorMessage(error));
    }
  }
}

/// Demo mode: dishes from this session's demo orders (any order that wasn't
/// cancelled, so the feature can be tried without the admin completing it).
/// Ratings are kept in memory and shown in Admin > Ratings.
class DemoRatingService implements RatingService {
  const DemoRatingService();

  @override
  bool get isDemo => true;

  @override
  Future<List<RateableDish>> dishesToRate() async =>
      AdminRepository.demo().demoDishesToRate();

  @override
  Future<void> rateDish(
    String menuItemId,
    int stars, {
    String comment = '',
  }) async {
    final problem = ratingInputProblem(stars, comment);
    if (problem != null) throw RatingSubmissionException(problem);
    AdminRepository.demo().saveDemoRating(
      menuItemId: menuItemId,
      stars: stars,
      comment: comment.trim(),
    );
  }
}

/// Longest comment the database accepts.
const int maxRatingCommentLength = 300;

/// Checks a rating before it is sent. Returns English text to show, or null.
String? ratingInputProblem(int stars, String comment) {
  if (stars < 1 || stars > 5) return 'Choose from 1 to 5 stars.';
  if (comment.trim().length > maxRatingCommentLength) {
    return 'Please keep your comment under 300 characters.';
  }
  return null;
}

const ratingsNotSetUpMessage =
    'Ratings are not available yet. Please try again later.';

/// Turns a database error into a message the customer can act on.
String ratingErrorMessage(Object error) {
  final detail = error is PostgrestException ? error.message : '';
  if (detail.contains('completed orders')) {
    return 'You can rate this dish once the restaurant completes your order.';
  }
  if (detail.contains('1 to 5 stars')) return 'Choose from 1 to 5 stars.';
  if (detail.contains('Comment is too long')) {
    return 'Please keep your comment under 300 characters.';
  }
  // The dish ratings migration hasn't been run on the database yet.
  if (detail.contains('rate_dish') ||
      detail.contains('my_dishes_to_rate') ||
      detail.contains('dish_ratings')) {
    return ratingsNotSetUpMessage;
  }
  return connectionProblemMessage;
}
