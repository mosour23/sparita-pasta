import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/delivery_app_link.dart';
import '../providers/restaurant_info_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/external_links.dart';

/// "Also on delivery apps": a button for each delivery app the admin turned
/// on in Admin -> Contact & VAT. Shows nothing when there are none.
class DeliveryAppsSection extends StatelessWidget {
  const DeliveryAppsSection({super.key, this.padding = EdgeInsets.zero});

  /// Space around the card, left out when there is nothing to show.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final List<DeliveryAppLink> apps =
        context.watch<RestaurantInfoProvider?>()?.info.visibleDeliveryApps ??
        const [];
    if (apps.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(padding: padding, child: _card(context, l10n, apps));
  }

  Widget _card(
    BuildContext context,
    AppLocalizations l10n,
    List<DeliveryAppLink> apps,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.delivery_dining_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.text('Also on delivery apps'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final app in apps)
                  OutlinedButton.icon(
                    onPressed: () => openExternalLink(context, app.uri!),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(l10n.orderOnApp(app.name)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
