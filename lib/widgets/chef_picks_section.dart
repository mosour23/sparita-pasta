import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import 'food_item_image.dart';
import 'food_item_options_sheet.dart';
import 'section_header.dart';

/// Horizontal carousel of the dishes the restaurant marks as featured.
class ChefPicksSection extends StatelessWidget {
  final List<FoodItemModel> featuredItems;
  final VoidCallback? onViewAll;

  const ChefPicksSection({
    super.key,
    required this.featuredItems,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    if (featuredItems.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: SectionHeader(
            title: context.l10n.text("Chef's Picks"),
            icon: Icons.local_fire_department_rounded,
            actionLabel: context.l10n.text('See all'),
            onAction: onViewAll,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 248,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            itemCount: featuredItems.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) =>
                _ChefPickCard(item: featuredItems[index]),
          ),
        ),
      ],
    );
  }
}

class _ChefPickCard extends StatelessWidget {
  final FoodItemModel item;

  const _ChefPickCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final bool isArabic = context.l10n.isArabic;
    final String name = context.l10n.text(item.localizedName(isArabic));
    final String description = context.l10n.text(
      item.localizedDescription(isArabic),
    );

    return SizedBox(
      width: 172,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showFoodItemOptionsSheet(context, item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FoodItemImage(
                assetPath: item.imageAsset,
                networkUrl: item.imageUrl,
                width: double.infinity,
                height: 116,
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
                        description,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              SaudiFormatters.formatSar(
                                item.price,
                                arabic: isArabic,
                              ),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: AppColors.secondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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

/// Round "+" button used on every dish card.
class AddToCartButton extends StatelessWidget {
  const AddToCartButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.size = 40,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.primary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }
}
