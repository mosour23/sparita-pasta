import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the customer's real loyalty points. Only exists when Supabase is
/// connected. Points are added by the database when staff mark an order
/// completed, and spent by `place_order` when a reward is used.
abstract class LoyaltyService {
  Future<int> fetchPoints();

  /// Meal card stamps: one per completed order. 6 stamps give a free meal.
  Future<int> fetchMealStamps();
}

class SupabaseLoyaltyService implements LoyaltyService {
  SupabaseLoyaltyService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

  @override
  Future<int> fetchPoints() async {
    final signedIn = await ensureSignedIn();
    final userId = _client.auth.currentUser?.id;
    if (!signedIn || userId == null) {
      throw StateError('Not signed in');
    }
    final row = await _client
        .from('profiles')
        .select('loyalty_points')
        .eq('id', userId)
        .maybeSingle();
    return (row?['loyalty_points'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> fetchMealStamps() async {
    final signedIn = await ensureSignedIn();
    final userId = _client.auth.currentUser?.id;
    if (!signedIn || userId == null) {
      throw StateError('Not signed in');
    }
    try {
      final row = await _client
          .from('profiles')
          .select('meal_stamps')
          .eq('id', userId)
          .maybeSingle();
      return (row?['meal_stamps'] as num?)?.toInt() ?? 0;
    } on PostgrestException catch (error) {
      // The 20261217 migration hasn't been run yet: no meal card.
      if (error.message.contains('meal_stamps')) return 0;
      rethrow;
    }
  }
}
