import 'package:flutter/material.dart';
import '../models/food_item_model.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';
import 'food_item_image.dart';
import 'food_item_options_sheet.dart';

/// A single row in the "Popular Items" vertical list on the Home Screen.
class PopularItemCard extends StatelessWidget {
  final FoodItemModel item;
  final VoidCallback? onTap;
  final bool englishOnly;

  const PopularItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.englishOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap ?? () => showFoodItemOptionsSheet(context, item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: FoodItemImage(
                  assetPath: item.imageAsset,
                  networkUrl: item.imageUrl,
                  width: 84,
                  height: 84,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      englishOnly
                          ? item.name
                          : context.l10n.text(
                              item.localizedName(context.l10n.isArabic),
                            ),
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      englishOnly
                          ? item.description
                          : context.l10n.text(
                              item.localizedDescription(context.l10n.isArabic),
                            ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.rating > 0) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 16, color: AppColors.primary),
                              const SizedBox(width: 2),
                              Text(
                                item.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (item.isFeatured) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              englishOnly
                                  ? "CHEF'S PICK"
                                  : context.l10n.text("CHEF'S PICK"),
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 82,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 82,
                      child: Text(
                        SaudiFormatters.formatSar(
                          item.price,
                          arabic: !englishOnly && context.l10n.isArabic,
                        ),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: AppColors.primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => showFoodItemOptionsSheet(context, item),
                        child: const Padding(
                          padding: EdgeInsets.all(7),
                          child: Icon(Icons.add_rounded,
                              color: Colors.white, size: 20),
                        ),
                      ),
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
