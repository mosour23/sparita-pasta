import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/loyalty_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Prominent loyalty dashboard shown at the top of the Home Screen.
///
/// Displays the user's current point balance, progress toward the next
/// reward tier, and two redeem actions ("Free Delivery" / "Free Meal").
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
    const int pointsForFreeMeal = LoyaltyProvider.freeMealCost;
    final bool canRedeemDelivery = currentPoints >= pointsForFreeDelivery;
    final bool canRedeemMeal = currentPoints >= pointsForFreeMeal;
    final int nextTarget = currentPoints < pointsForFreeDelivery
        ? pointsForFreeDelivery
        : pointsForFreeMeal;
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
                  canRedeemMeal,
                  pointsForFreeDelivery - currentPoints > 0
                      ? pointsForFreeDelivery - currentPoints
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
                children: [
                  Expanded(
                    child: _RedeemChip(
                      label: context.l10n.text('Free Delivery'),
                      subLabel: context.l10n.isArabic
                          ? '$pointsForFreeDelivery نقطة'
                          : '$pointsForFreeDelivery pts',
                      icon: Icons.delivery_dining_rounded,
                      enabled: canRedeemDelivery,
                      onTap: () => _redeem(context, freeDelivery: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RedeemChip(
                      label: context.l10n.text('Free Meal'),
                      subLabel: context.l10n.isArabic
                          ? '$pointsForFreeMeal نقطة'
                          : '$pointsForFreeMeal pts',
                      icon: Icons.restaurant_rounded,
                      enabled: canRedeemMeal,
                      onTap: () => _redeem(context, freeDelivery: false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _redeem(BuildContext context, {required bool freeDelivery}) {
    final bool redeemed = freeDelivery
        ? context.read<LoyaltyProvider>().redeemFreeDelivery()
        : context.read<LoyaltyProvider>().redeemFreeMeal();
    final String rewardName = context.l10n.text(
      freeDelivery ? 'Free Delivery' : 'Free Meal',
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.loyaltyActionMessage(rewardName, redeemed: redeemed),
          ),
          behavior: SnackBarBehavior.floating,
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
