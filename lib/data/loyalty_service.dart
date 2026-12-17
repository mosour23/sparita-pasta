import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the customer's meal card stamps. Only exists when Supabase is
/// connected. The database adds a stamp when staff complete an order and
/// uses them when `place_order` gets the free meal.
abstract class LoyaltyService {
  /// Meal card stamps: one per completed order.
  Future<int> fetchMealStamps();
}

class SupabaseLoyaltyService implements LoyaltyService {
  SupabaseLoyaltyService(this._client, {required this.ensureSignedIn});

  final SupabaseClient _client;
  final Future<bool> Function() ensureSignedIn;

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
