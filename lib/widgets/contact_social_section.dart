import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/restaurant_branch.dart';
import '../models/restaurant_info.dart';
import '../providers/branch_provider.dart';
import '../providers/restaurant_info_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/external_links.dart';

/// WhatsApp, Instagram, Snapchat, TikTok and a Google Maps link for each
/// branch, plus the VAT registration number. The links come from
/// Admin -> Contact & VAT.
class ContactSocialSection extends StatelessWidget {
  const ContactSocialSection({super.key, this.showTitle = true});

  /// Off when the screen already shows a heading above the card.
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    final RestaurantInfo info =
        context.watch<RestaurantInfoProvider?>()?.info ??
        const RestaurantInfo();
    final List<RestaurantBranch> branches =
        context.watch<BranchProvider?>()?.branches ?? restaurantBranches;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTitle) ...[
              Row(
                children: [
                  const Icon(Icons.share_rounded, color: AppColors.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.text('Contact & Social Media'),
                      style: textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _LinkButton(
                  icon: FontAwesomeIcons.whatsapp,
                  label: l10n.text('WhatsApp'),
                  uri: info.whatsappUri(arabic: arabic),
                ),
                _LinkButton(
                  icon: FontAwesomeIcons.instagram,
                  label: l10n.text('Instagram'),
                  uri: info.instagramUri,
                ),
                _LinkButton(
                  icon: FontAwesomeIcons.snapchat,
                  label: l10n.text('Snapchat'),
                  uri: info.snapchatUri,
                ),
                _LinkButton(
                  icon: FontAwesomeIcons.tiktok,
                  label: l10n.text('TikTok'),
                  uri: info.tiktokUri,
                ),
                for (final branch in branches)
                  _LinkButton(
                    icon: FontAwesomeIcons.mapLocationDot,
                    label:
                        '${l10n.text('Google Maps')} · ${l10n.text(branch.localizedName(arabic))}',
                    uri: branch.mapQuery.trim().isEmpty ? null : branch.mapUri,
                  ),
              ],
            ),
            if (info.vatNumber.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              VatNumberText(vatNumber: info.vatNumber),
            ],
          ],
        ),
      ),
    );
  }
}

/// "VAT registration number: 3XXXXXXXXXXXXX3", with the digits kept left to
/// right in Arabic.
class VatNumberText extends StatelessWidget {
  const VatNumberText({super.key, required this.vatNumber, this.style});

  final String vatNumber;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final TextStyle? textStyle = style ?? Theme.of(context).textTheme.bodySmall;
    return Wrap(
      spacing: AppSpacing.xs,
      children: [
        Text(
          '${context.l10n.text('VAT registration number')}:',
          style: textStyle,
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(vatNumber, style: textStyle),
        ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({
    required this.icon,
    required this.label,
    required this.uri,
  });

  final FaIconData icon;
  final String label;
  final Uri? uri;

  @override
  Widget build(BuildContext context) {
    final Uri? target = uri;
    return OutlinedButton.icon(
      onPressed: () {
        if (target != null) {
          openExternalLink(context, target);
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.text('This link has not been set up yet.'),
              ),
            ),
          );
      },
      icon: FaIcon(icon, size: 18),
      label: Text(label),
    );
  }
}
