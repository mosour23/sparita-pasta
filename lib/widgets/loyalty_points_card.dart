import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/loyalty_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Prominent loyalty dashboard shown at the top of the Home Screen.
///
/// Displays the user's current point balance, progress toward the next
/// reward tier, the owner's three rewards (Free Delivery, Free Pepsi,
/// Free Salad) and the meal card (buy 6 meals, get the 7th free).
/// Colors intentionally use the Secondary (burgundy) brand color as the
/// card surface so it reads as a premium, distinct "wallet" element
/// against the warm off-white background.
class LoyaltyPointsCard extends StatelessWidget {
  final VoidCallback? onTapCard;

  const LoyaltyPointsCard({super.key, this.onTapCard});

  @override
  Widget build(BuildContext context) {
    final LoyaltyProvider loyalty = context.watch<LoyaltyProvider>();
    final int currentPoints = loyalty.points;
    const int pointsForFreeDelivery = LoyaltyProvider.freeDeliveryCost;
    const int pointsForFreePepsi = LoyaltyProvider.freePepsiCost;
    const int pointsForFreeSalad = LoyaltyProvider.freeSaladCost;
    final bool canRedeemDelivery = currentPoints >= pointsForFreeDelivery;
    final bool canRedeemPepsi = currentPoints >= pointsForFreePepsi;
    final bool canRedeemSalad = currentPoints >= pointsForFreeSalad;
    final int nextTarget = currentPoints < pointsForFreeDelivery
        ? pointsForFreeDelivery
        : currentPoints < pointsForFreePepsi
        ? pointsForFreePepsi
        : pointsForFreeSalad;
    final double progressToNextReward = (currentPoints / nextTarget).clamp(
      0.0,
      1.0,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTapCard,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.secondary, Color(0xFF4A1B23)],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.secondary.withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Wraps instead of pushing the badge off the card.
                  Flexible(
                    child: Text(
                      context.l10n.text('Your Rewards'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!loyalty.isLive)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        context.l10n.text('DEMO'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // Shrinks slightly instead of overflowing with large text.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$currentPoints',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      context.l10n.text('points'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progressToNextReward,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.15),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.rewardProgress(
                  canRedeemSalad,
                  nextTarget - currentPoints > 0
                      ? nextTarget - currentPoints
                      : 0,
                ),
                style: const TextStyle(color: Colors.white60, fontSize: 12.5),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.text(
                  loyalty.isLive
                      ? 'Earn 1 point for every SAR 10 once your order is completed.'
                      : 'Sample points balance; not linked to a customer account.',
                ),
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _RedeemChip(
                      label: context.l10n.text('Free Delivery'),
                      subLabel: _pointsLabel(context, pointsForFreeDelivery),
                      icon: Icons.delivery_dining_rounded,
                      enabled: canRedeemDelivery,
                      onTap: () => _redeem(context, _Reward.delivery),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _RedeemChip(
                      label: context.l10n.text('Free Pepsi'),
                      subLabel: _pointsLabel(context, pointsForFreePepsi),
                      icon: Icons.local_drink_rounded,
                      enabled: canRedeemPepsi,
                      onTap: () => _redeem(context, _Reward.pepsi),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _RedeemChip(
                      label: context.l10n.text('Free Salad'),
                      subLabel: _pointsLabel(context, pointsForFreeSalad),
                      icon: Icons.eco_rounded,
                      enabled: canRedeemSalad,
                      onTap: () => _redeem(context, _Reward.salad),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _MealCard(
                stamps: loyalty.mealStamps,
                canUseFreeMeal: loyalty.canUseFreeMealStamp,
                onUseFreeMeal: () => _redeem(context, _Reward.mealCard),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _pointsLabel(BuildContext context, int points) =>
      context.l10n.isArabic ? '$points نقطة' : '$points pts';

  void _redeem(BuildContext context, _Reward reward) {
    final LoyaltyProvider loyalty = context.read<LoyaltyProvider>();
    final bool redeemed = switch (reward) {
      _Reward.delivery => loyalty.redeemFreeDelivery(),
      _Reward.pepsi => loyalty.redeemFreePepsi(),
      _Reward.salad => loyalty.redeemFreeSalad(),
      _Reward.mealCard => loyalty.redeemFreeMealStamp(),
    };
    final String rewardName = context.l10n.text(switch (reward) {
      _Reward.delivery => 'Free Delivery',
      _Reward.pepsi => 'Free Pepsi',
      _Reward.salad => 'Free Salad',
      _Reward.mealCard => LoyaltyProvider.stampMealReward,
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            reward == _Reward.mealCard && !redeemed
                ? context.l10n.text(
                    'You already chose a reward for your next order.',
                  )
                : context.l10n.loyaltyActionMessage(
                    rewardName,
                    redeemed: redeemed,
                  ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

enum _Reward { delivery, pepsi, salad, mealCard }

/// The owner's meal card: buy 6 meals, the 7th is free. One stamp is added
/// for each completed order.
class _MealCard extends StatelessWidget {
  const _MealCard({
    required this.stamps,
    required this.canUseFreeMeal,
    required this.onUseFreeMeal,
  });

  final int stamps;
  final bool canUseFreeMeal;
  final VoidCallback onUseFreeMeal;

  @override
  Widget build(BuildContext context) {
    const int needed = LoyaltyProvider.stampsForFreeMeal;
    final int filled = stamps.clamp(0, needed);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.text('Meal card'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            context.l10n.text('Buy 6 meals, get the 7th free'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Semantics(
            label: context.l10n.mealStampsProgress(filled, needed),
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (int i = 0; i < needed; i++)
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < filled
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.12),
                      ),
                      child: Icon(
                        i < filled
                            ? Icons.check_rounded
                            : Icons.restaurant_rounded,
                        size: 16,
                        color: i < filled ? Colors.white : Colors.white38,
                      ),
                    ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white54),
                    ),
                    child: const Icon(
                      Icons.card_giftcard_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.mealStampsProgress(filled, needed),
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
          if (canUseFreeMeal) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onUseFreeMeal,
                icon: const Icon(Icons.card_giftcard_rounded),
                label: Text(context.l10n.text('Use my free meal')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small redeem action used inside [LoyaltyPointsCard].
/// Disabled (locked) state is shown when the user hasn't hit the threshold.
class _RedeemChip extends StatelessWidget {
  final String label;
  final String subLabel;
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _RedeemChip({
    required this.label,
    required this.subLabel,
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          child: Column(
            children: [
              Icon(
                enabled ? icon : Icons.lock_outline_rounded,
                color: enabled ? Colors.white : Colors.white38,
                size: 20,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: enabled ? Colors.white : Colors.white38,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subLabel,
                style: TextStyle(
                  color: enabled ? Colors.white70 : Colors.white24,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
