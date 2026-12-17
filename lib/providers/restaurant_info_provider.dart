import 'package:flutter/foundation.dart';

import '../data/admin_repository.dart';
import '../data/supabase_config.dart';
import '../models/order_offers.dart';
import '../models/restaurant_info.dart';

/// The restaurant's contact links, VAT number and offers for customer
/// screens.
/// Keeps the built-in values when the settings cannot be loaded.
class RestaurantInfoProvider extends ChangeNotifier {
  RestaurantInfoProvider({AdminRepository? repository})
    : _repository = repository;

  final AdminRepository? _repository;
  RestaurantInfo _info = const RestaurantInfo();
  bool _disposed = false;

  RestaurantInfo get info => _info;

  /// After the admin saves new offers, so customer screens update at once.
  void updateOffers(OrderOffers offers) {
    _info = _info.copyWith(offers: offers);
    if (!_disposed) notifyListeners();
  }

  AdminRepository get _source {
    final override = _repository;
    if (override != null) return override;
    final client = SupabaseConfig.client;
    return client == null ? AdminRepository.demo() : AdminRepository(client);
  }

  Future<void> load() async {
    try {
      final row = await _source.restaurantInfo();
      if (row == null) return;
      _info = RestaurantInfo.fromMap(row);
    } catch (_) {
      return;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
