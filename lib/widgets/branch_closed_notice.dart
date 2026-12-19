import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/branch_hours.dart';
import '../models/restaurant_branch.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Shown at checkout when the chosen branch is not taking orders, with when
/// it opens again.
class BranchClosedNotice extends StatelessWidget {
  const BranchClosedNotice({
    super.key,
    required this.branch,
    required this.now,
  });

  final RestaurantBranch branch;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final opening = branch.nextOpeningAfter(now);
    final String detail = branch.ordersPaused
        ? l10n.text('Orders are paused for now. Please try again later.')
        : opening == null
        ? l10n.text('Please try again later or choose another branch.')
        : arabic
        ? 'يبدأ استقبال الطلبات ${nextOpeningLabel(opening, now, arabic: true)}.'
        : 'Orders open ${nextOpeningLabel(opening, now, arabic: false)}.';
    return Container(
      key: const ValueKey('branch-closed-notice'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.schedule_rounded, color: AppColors.warning),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.text('This branch is closed right now'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(detail, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
