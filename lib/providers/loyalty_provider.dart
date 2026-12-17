import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/loyalty_service.dart';

/// The meal card: buy [mealsNeeded] meals, get the next one free.
///
/// Loyalty points were swapped for offers the admin sets (delivery fee, free
/// delivery and free items by order total, see `OrderOffers`), so the meal
/// card is the only reward the customer chooses.
///
/// Demo mode (no [LoyaltyService]): 5 sample stamps kept on the phone. Each
/// demo order adds a stamp, so the free meal can be tried.
///
/// Connected mode: stamps come from the database, which adds one when staff
/// complete an order. Choosing the free meal only holds the stamps; the
/// database uses them when the order is placed.
class LoyaltyProvider extends ChangeNotifier {
  LoyaltyProvider({LoyaltyService? service})
    : _service = service,
      _stamps = service == null ? 5 : 0 {
    if (service != null) {
      // Staff may complete an order while the app is in the background.
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    }
  }

  /// Name of the meal card reward, also its label in checkout.
  static const String stampMealReward = 'Free meal (meal card)';

  final LoyaltyService? _service;
  AppLifecycleListener? _lifecycle;
  int _stamps;
  int _heldStamps = 0;
  bool _mealCardEnabled = true;
  int _mealsNeeded = 6;
  String? _redeemedReward;
  bool _isLoading = false;
  Object? _loadError;
  bool _disposed = false;

  /// True when stamps come from the restaurant's database.
  bool get isLive => _service != null;

  /// Stamps available, after a free meal chosen for the next order.
  int get mealStamps => _stamps - _heldStamps;
  bool get mealCardEnabled => _mealCardEnabled;

  /// Completed orders needed for a free meal, set by the admin.
  int get mealsNeeded => _mealsNeeded;
  bool get canUseFreeMealStamp =>
      _mealCardEnabled && mealStamps >= _mealsNeeded;
  String? get redeemedReward => _redeemedReward;
  bool get hasRedeemedReward => _redeemedReward != null;
  bool get isLoading => _isLoading;
  Object? get loadError => _loadError;

  /// The code `place_order` expects for the chosen reward, or null.
  String? get rewardCode =>
      _redeemedReward == stampMealReward ? 'stamp_free_meal' : null;

  /// Applies the admin's meal card settings. Drops a chosen free meal when
  /// the meal card was switched off or now needs more stamps.
  void configureMealCard({required bool enabled, required int mealsNeeded}) {
    if (enabled == _mealCardEnabled && mealsNeeded == _mealsNeeded) return;
    final bool hadFreeMeal = _redeemedReward == stampMealReward;
    if (hadFreeMeal && !isLive) _stamps += _mealsNeeded;
    _mealCardEnabled = enabled;
    _mealsNeeded = mealsNeeded;
    if (hadFreeMeal) {
      _heldStamps = 0;
      _redeemedReward = null;
    }
    _notify();
  }

  /// [freeMealValue] is the price of the most expensive dish in the cart,
  /// which the meal card makes free. Never more than the order itself.
  double discountForSubtotal(double subtotal, {double freeMealValue = 0}) {
    if (_redeemedReward != stampMealReward) return 0;
    return subtotal < freeMealValue ? subtotal : freeMealValue;
  }

  /// Reads the stamps from the database. Does nothing in demo mode. If they
  /// no longer cover the chosen free meal, it is removed.
  Future<void> refresh() async {
    final service = _service;
    if (service == null || _isLoading) return;
    _isLoading = true;
    _notify();
    try {
      _stamps = await service.fetchMealStamps();
      _loadError = null;
      if (_stamps < _heldStamps) {
        _heldStamps = 0;
        _redeemedReward = null;
      }
    } catch (error) {
      _loadError = error;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Uses the meal card: the most expensive dish of the next order is free.
  bool redeemFreeMealStamp() {
    if (!canUseFreeMealStamp || hasRedeemedReward) return false;
    if (isLive) {
      _heldStamps = _mealsNeeded;
    } else {
      _stamps -= _mealsNeeded;
    }
    _redeemedReward = stampMealReward;
    _notify();
    return true;
  }

  /// Demo mode only: a finished demo order adds a stamp, unless it used the
  /// free meal. In connected mode the database adds stamps when staff mark an
  /// order completed.
  void demoOrderCompleted() {
    if (isLive || !_mealCardEnabled || _redeemedReward == stampMealReward) {
      return;
    }
    _stamps += 1;
    _notify();
  }

  /// Removes the chosen free meal. In connected mode its held stamps are
  /// released; in demo mode they stay used, as for any demo order.
  void clearRedeemedReward() {
    _heldStamps = 0;
    _redeemedReward = null;
    _notify();
  }

  /// Gives back the stamps of a free meal the customer took off before
  /// ordering.
  void cancelFreeMeal() {
    if (_redeemedReward != stampMealReward) return;
    if (!isLive) _stamps += _mealsNeeded;
    clearRedeemedReward();
  }

  /// Call after an order is accepted. In connected mode the database has used
  /// the stamps, so they are taken off here too and read again.
  void orderPlaced() {
    _stamps -= _heldStamps;
    clearRedeemedReward();
    unawaited(refresh());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle?.dispose();
    super.dispose();
  }
}
