import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/loyalty_service.dart';

/// Loyalty points and the reward chosen for the next order.
///
/// Demo mode (no [LoyaltyService]): a sample balance of 320 points and 5
/// meal stamps kept on the phone. Each demo order adds a stamp, so the free
/// meal can be tried.
///
/// Rewards follow the owner's list: Free Delivery (150 points), a free Pepsi
/// (300) and a free salad (500). The meal card gives the most expensive dish
/// free after 6 completed orders.
///
/// Connected mode: the balance comes from the database. Choosing a reward
/// only holds its points; the database spends them when the order is placed,
/// and the balance is then read again.
class LoyaltyProvider extends ChangeNotifier {
  LoyaltyProvider({LoyaltyService? service})
    : _service = service,
      _points = service == null ? 320 : 0,
      _stamps = service == null ? 5 : 0 {
    if (service != null) {
      // Staff may complete an order while the app is in the background.
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    }
  }

  static const int freeDeliveryCost = 150;
  static const int freePepsiCost = 300;
  static const int freeSaladCost = 500;
  static const int freeMealCost = 500;
  static const int stampsForFreeMeal = 6;
  static const double freeDeliveryDiscount = 5.00;
  static const double freePepsiDiscount = 3.00;
  static const double freeSaladDiscount = 15.00;
  static const double freeMealDiscount = 24.90;
  static const int pointsPerReward = 100;
  static const double pointsRewardDiscount = 10.00;

  final LoyaltyService? _service;
  AppLifecycleListener? _lifecycle;
  int _points;
  int _stamps;
  int _heldPoints = 0;
  int _heldStamps = 0;
  String? _redeemedReward;
  bool _isLoading = false;
  Object? _loadError;
  bool _disposed = false;

  /// True when points come from the restaurant's database.
  bool get isLive => _service != null;

  /// Points available to spend, after any reward chosen for the next order.
  int get points => _points - _heldPoints;

  /// Meal card stamps available, after a free meal chosen for the next order.
  int get mealStamps => _stamps - _heldStamps;
  bool get canUseFreeMealStamp => mealStamps >= stampsForFreeMeal;
  String? get redeemedReward => _redeemedReward;
  bool get hasRedeemedReward => _redeemedReward != null;
  bool get isLoading => _isLoading;
  Object? get loadError => _loadError;

  /// The code `place_order` expects for the chosen reward, or null.
  String? get rewardCode => switch (_redeemedReward) {
    'Free Delivery' => 'free_delivery',
    'Free Meal' => 'free_meal',
    'Free Pepsi' => 'free_pepsi',
    'Free Salad' => 'free_salad',
    stampMealReward => 'stamp_free_meal',
    '100 Points Redeemed' => 'points_100',
    _ => null,
  };

  int pointsToBeEarned(double subtotal) => subtotal ~/ 10;

  /// Name of the meal card reward, also its label in checkout.
  static const String stampMealReward = 'Free meal (meal card)';

  /// Never more than the order itself, matching the database.
  /// [freeMealValue] is the price of the most expensive dish in the cart,
  /// which the meal card makes free.
  double discountForSubtotal(double subtotal, {double freeMealValue = 0}) {
    final double discount = switch (_redeemedReward) {
      'Free Delivery' => freeDeliveryDiscount,
      'Free Pepsi' => freePepsiDiscount,
      'Free Salad' => freeSaladDiscount,
      'Free Meal' => freeMealDiscount,
      stampMealReward => freeMealValue,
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
      _stamps = await service.fetchMealStamps();
      _loadError = null;
      if (_points < _heldPoints || _stamps < _heldStamps) {
        _heldPoints = 0;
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

  bool redeemPoints() => _redeem(pointsPerReward, '100 Points Redeemed');

  bool redeemFreeDelivery() => _redeem(freeDeliveryCost, 'Free Delivery');

  bool redeemFreeMeal() => _redeem(freeMealCost, 'Free Meal');
  bool redeemFreePepsi() => _redeem(freePepsiCost, 'Free Pepsi');
  bool redeemFreeSalad() => _redeem(freeSaladCost, 'Free Salad');

  /// Uses 6 meal card stamps: the most expensive dish of the next order is
  /// free. Only one reward per order.
  bool redeemFreeMealStamp() {
    if (!canUseFreeMealStamp || hasRedeemedReward) return false;
    if (isLive) {
      _heldStamps = stampsForFreeMeal;
    } else {
      _stamps -= stampsForFreeMeal;
    }
    _redeemedReward = stampMealReward;
    _notify();
    return true;
  }

  /// Demo mode only: a finished demo order adds a meal card stamp, unless it
  /// used the free meal. In connected mode the database adds stamps when
  /// staff mark an order completed.
  void demoOrderCompleted() {
    if (isLive || _redeemedReward == stampMealReward) return;
    _stamps += 1;
    _notify();
  }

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
    _heldStamps = 0;
    _redeemedReward = null;
    _notify();
  }

  /// Call after an order is accepted. In connected mode the database has
  /// spent the reward's points, so they are taken off here too and the
  /// balance is read again.
  void orderPlaced() {
    _points -= _heldPoints;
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
