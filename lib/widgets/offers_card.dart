import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../models/order_offers.dart';
import '../providers/catalog_provider.dart';
import '../providers/loyalty_provider.dart';
import '../providers/restaurant_info_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';

/// The restaurant's offers on Home, as the admin set them: free delivery and
/// free items from an order total, and the meal card (buy N meals, get the
/// next one free). These replaced loyalty points.
class OffersCard extends StatelessWidget {
  const OffersCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    final LoyaltyProvider loyalty = context.watch<LoyaltyProvider>();
    final OrderOffers offers =
        context.watch<RestaurantInfoProvider?>()?.info.offers ??
        const OrderOffers();
    final List<FoodItemModel> menu =
        context.watch<CatalogProvider?>()?.items ?? FoodItemModel.mockPopular();
    String price(double value) =>
        SaudiFormatters.formatSar(value, arabic: arabic);

    final lines = <Widget>[
      if (offers.hasFreeDeliveryOffer)
        _OfferRow(
          icon: Icons.delivery_dining_rounded,
          text: l10n.freeDeliveryFrom(price(offers.freeDeliveryMin!)),
        ),
      for (final offer in offers.sortedFreeItems)
        for (final item in menu.where((i) => i.id == offer.menuItemId).take(1))
          _OfferRow(
            icon: Icons.card_giftcard_rounded,
            text: l10n.freeItemFrom(
              item.localizedName(arabic),
              price(offer.minOrder),
            ),
          ),
    ];
    if (lines.isEmpty && !loyalty.mealCardEnabled) {
      return const SizedBox.shrink();
    }

    return Container(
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
            children: [
              Expanded(
                child: Text(
                  l10n.text('Offers'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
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
                    l10n.text('DEMO'),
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
          if (lines.isNotEmpty) ...[const SizedBox(height: 10), ...lines],
          if (loyalty.mealCardEnabled) ...[
            const SizedBox(height: 14),
            _MealCard(
              stamps: loyalty.mealStamps,
              needed: loyalty.mealsNeeded,
              canUseFreeMeal: loyalty.canUseFreeMealStamp,
              onUseFreeMeal: () => _useFreeMeal(context),
            ),
          ],
        ],
      ),
    );
  }

  void _useFreeMeal(BuildContext context) {
    final bool redeemed = context.read<LoyaltyProvider>().redeemFreeMealStamp();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.text(
              redeemed
                  ? 'Your next order gets its most expensive dish free.'
                  : 'You already chose your free meal.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}

/// Buy [needed] meals, get the next free. One stamp per completed order.
class _MealCard extends StatelessWidget {
  const _MealCard({
    required this.stamps,
    required this.needed,
    required this.canUseFreeMeal,
    required this.onUseFreeMeal,
  });

  final int stamps;
  final int needed;
  final bool canUseFreeMeal;
  final VoidCallback onUseFreeMeal;

  @override
  Widget build(BuildContext context) {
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
            context.l10n.mealCardRule(needed),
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
