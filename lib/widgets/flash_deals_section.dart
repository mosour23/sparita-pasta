import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import 'chef_picks_section.dart' show AddToCartButton;
import 'food_item_image.dart';
import 'food_item_options_sheet.dart';
import 'section_header.dart';

/// "Flash Deals" carousel on Home: dishes whose price is lower than their
/// price before the deal ([FoodItemModel.isDeal]). Hidden when there are none.
class FlashDealsSection extends StatelessWidget {
  final List<FoodItemModel> flashDeals;
  final VoidCallback? onViewAll;

  const FlashDealsSection({
    super.key,
    required this.flashDeals,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    if (flashDeals.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: SectionHeader(
            title: context.l10n.text('Flash Deals'),
            icon: Icons.bolt_rounded,
            actionLabel: onViewAll == null
                ? null
                : context.l10n.text('See all'),
            onAction: onViewAll,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          // The photo keeps its 116 px; the text part grows with large text
          // so the card never overflows.
          height:
              116 +
              132 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.2),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            itemCount: flashDeals.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) =>
                _FlashDealCard(item: flashDeals[index]),
          ),
        ),
      ],
    );
  }
}

class _FlashDealCard extends StatelessWidget {
  final FoodItemModel item;

  const _FlashDealCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final bool isArabic = context.l10n.isArabic;
    final String name = context.l10n.text(item.localizedName(isArabic));
    final int percentOff = item.dealPercentOff;

    return SizedBox(
      width: 172,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: () => showFoodItemOptionsSheet(context, item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  FoodItemImage(
                    assetPath: item.imageAsset,
                    networkUrl: item.imageUrl,
                    width: double.infinity,
                    height: 116,
                  ),
                  if (percentOff > 0)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          context.l10n.percentOff(percentOff),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.text(item.localizedDescription(isArabic)),
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  SaudiFormatters.formatSar(
                                    item.originalPrice ?? item.price,
                                    arabic: isArabic,
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        decoration: TextDecoration.lineThrough,
                                        color: AppColors.textMuted,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  SaudiFormatters.formatSar(
                                    item.price,
                                    arabic: isArabic,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          AddToCartButton(
                            size: 34,
                            tooltip: context.l10n.text('Add to cart'),
                            onPressed: () =>
                                showFoodItemOptionsSheet(context, item),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
