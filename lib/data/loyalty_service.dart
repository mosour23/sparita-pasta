import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the customer's real loyalty points. Only exists when Supabase is
/// connected. Points are added by the database when staff mark an order
/// completed, and spent by `place_order` when a reward is used.
abstract class LoyaltyService {
  Future<int> fetchPoints();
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
}
