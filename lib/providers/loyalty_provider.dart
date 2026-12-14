import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/loyalty_service.dart';

/// Loyalty points and the reward chosen for the next order.
///
/// Demo mode (no [LoyaltyService]): a sample balance of 320 points kept on
/// the phone, exactly as before.
///
/// Connected mode: the balance comes from the database. Choosing a reward
/// only holds its points; the database spends them when the order is placed,
/// and the balance is then read again.
class LoyaltyProvider extends ChangeNotifier {
  LoyaltyProvider({LoyaltyService? service})
    : _service = service,
      _points = service == null ? 320 : 0 {
    if (service != null) {
      // Staff may complete an order while the app is in the background.
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    }
  }

  static const int freeDeliveryCost = 150;
  static const int freeMealCost = 500;
  static const double freeDeliveryDiscount = 5.00;
  static const double freeMealDiscount = 24.90;
  static const int pointsPerReward = 100;
  static const double pointsRewardDiscount = 10.00;

  final LoyaltyService? _service;
  AppLifecycleListener? _lifecycle;
  int _points;
  int _heldPoints = 0;
  String? _redeemedReward;
  bool _isLoading = false;
  Object? _loadError;
  bool _disposed = false;

  /// True when points come from the restaurant's database.
  bool get isLive => _service != null;

  /// Points available to spend, after any reward chosen for the next order.
  int get points => _points - _heldPoints;
  String? get redeemedReward => _redeemedReward;
  bool get hasRedeemedReward => _redeemedReward != null;
  bool get isLoading => _isLoading;
  Object? get loadError => _loadError;

  /// The code `place_order` expects for the chosen reward, or null.
  String? get rewardCode => switch (_redeemedReward) {
    'Free Delivery' => 'free_delivery',
    'Free Meal' => 'free_meal',
    '100 Points Redeemed' => 'points_100',
    _ => null,
  };

  int pointsToBeEarned(double subtotal) => subtotal ~/ 10;

  /// Never more than the order itself, matching the database.
  double discountForSubtotal(double subtotal) {
    final double discount = switch (_redeemedReward) {
      'Free Delivery' => freeDeliveryDiscount,
      'Free Meal' => freeMealDiscount,
      '100 Points Redeemed' => pointsRewardDiscount,
      _ => 0,
    };
    return subtotal < discount ? subtotal : discount;
  }

  /// Reads the balance from the database. Does nothing in demo mode. If the
  /// balance no longer covers the chosen reward, the reward is removed.
  Future<void> refresh() async {
    final service = _service;
    if (service == null || _isLoading) return;
    _isLoading = true;
    _notify();
    try {
      _points = await service.fetchPoints();
      _loadError = null;
      if (_points < _heldPoints) {
        _heldPoints = 0;
        _redeemedReward = null;
      }
    } catch (error) {
      _loadError = error;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  bool redeemPoints() => _redeem(pointsPerReward, '100 Points Redeemed');

  bool redeemFreeDelivery() => _redeem(freeDeliveryCost, 'Free Delivery');

  bool redeemFreeMeal() => _redeem(freeMealCost, 'Free Meal');

  bool _redeem(int cost, String reward) {
    if (points < cost || hasRedeemedReward) return false;
    if (isLive) {
      _heldPoints = cost;
    } else {
      _points -= cost;
    }
    _redeemedReward = reward;
    _notify();
    return true;
  }

  void awardPointsForSpend(double subtotal) {
    _points += pointsToBeEarned(subtotal);
    _notify();
  }

  /// Removes the chosen reward. In connected mode its held points are
  /// released; in demo mode they stay spent, as before.
  void clearRedeemedReward() {
    _heldPoints = 0;
    _redeemedReward = null;
    _notify();
  }

  /// Call after an order is accepted. In connected mode the database has
  /// spent the reward's points, so they are taken off here too and the
  /// balance is read again.
  void orderPlaced() {
    _points -= _heldPoints;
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
