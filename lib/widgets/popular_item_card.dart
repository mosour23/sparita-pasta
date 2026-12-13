import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import 'chef_picks_section.dart' show AddToCartButton;
import 'food_item_image.dart';
import 'food_item_options_sheet.dart';

/// A dish row used in the Home menu list and the Menu tab.
///
/// Names, descriptions and prices follow the app language.
class PopularItemCard extends StatelessWidget {
  final FoodItemModel item;
  final VoidCallback? onTap;

  /// Shows the small "Chef's pick" tag. Off by default so lists where most
  /// dishes are featured don't repeat the same badge on every row.
  final bool showFeaturedBadge;

  const PopularItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.showFeaturedBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isArabic = context.l10n.isArabic;
    final VoidCallback open =
        onTap ?? () => showFoodItemOptionsSheet(context, item);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Hero(
                tag: 'dish_image_${item.id}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  child: FoodItemImage(
                    assetPath: item.imageAsset,
                    networkUrl: item.imageUrl,
                    width: 88,
                    height: 88,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.text(item.localizedName(isArabic)),
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.text(item.localizedDescription(isArabic)),
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                SaudiFormatters.formatSar(
                                  item.price,
                                  arabic: isArabic,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.secondary,
                                ),
                              ),
                              if (item.rating > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 15,
                                      color: AppColors.warning,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      item.rating.toStringAsFixed(1),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium,
                                    ),
                                  ],
                                ),
                              if (showFeaturedBadge && item.isFeatured)
                                _Tag(label: context.l10n.text("CHEF'S PICK")),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AddToCartButton(
                          tooltip: context.l10n.text('Add to cart'),
                          onPressed: open,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
