import 'package:flutter/foundation.dart';

class LoyaltyProvider extends ChangeNotifier {
  static const int freeDeliveryCost = 150;
  static const int freeMealCost = 500;
  static const double freeDeliveryDiscount = 5.00;
  static const double freeMealDiscount = 24.90;
  static const int pointsPerReward = 100;
  static const double pointsRewardDiscount = 10.00;

  int _points = 320;
  String? _redeemedReward;

  int get points => _points;
  String? get redeemedReward => _redeemedReward;
  bool get hasRedeemedReward => _redeemedReward != null;

  int pointsToBeEarned(double subtotal) => subtotal ~/ 10;

  double discountForSubtotal(double subtotal) {
    if (_redeemedReward == 'Free Delivery') return freeDeliveryDiscount;
    if (_redeemedReward == 'Free Meal') {
      return subtotal < freeMealDiscount ? subtotal : freeMealDiscount;
    }
    if (_redeemedReward == '100 Points Redeemed') {
      return subtotal < pointsRewardDiscount ? subtotal : pointsRewardDiscount;
    }
    return 0;
  }

  bool redeemPoints() {
    if (_points < pointsPerReward || hasRedeemedReward) return false;
    _points -= pointsPerReward;
    _redeemedReward = '100 Points Redeemed';
    notifyListeners();
    return true;
  }

  void awardPointsForSpend(double subtotal) {
    _points += pointsToBeEarned(subtotal);
    notifyListeners();
  }

  bool redeemFreeDelivery() {
    if (_points < freeDeliveryCost || hasRedeemedReward) return false;
    _points -= freeDeliveryCost;
    _redeemedReward = 'Free Delivery';
    notifyListeners();
    return true;
  }

  bool redeemFreeMeal() {
    if (_points < freeMealCost || hasRedeemedReward) return false;
    _points -= freeMealCost;
    _redeemedReward = 'Free Meal';
    notifyListeners();
    return true;
  }

  void clearRedeemedReward() {
    _redeemedReward = null;
    notifyListeners();
  }
}
