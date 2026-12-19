import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../theme/app_colors.dart';

/// Average stars for a dish, with the number of ratings when they come from
/// customers (the sample menu shows example stars without a count).
class DishRatingBadge extends StatelessWidget {
  const DishRatingBadge({super.key, required this.item});

  final FoodItemModel item;

  @override
  Widget build(BuildContext context) {
    final average = item.rating.toStringAsFixed(1);
    return Semantics(
      label: context.l10n.ratingSemantics(average, item.ratingCount),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 15, color: AppColors.warning),
          const SizedBox(width: 2),
          Text(
            item.ratingCount > 0 ? '$average (${item.ratingCount})' : average,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
