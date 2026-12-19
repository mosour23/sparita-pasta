import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/restaurant_branch.dart';
import '../providers/language_provider.dart';
import '../providers/branch_provider.dart';
import '../theme/app_colors.dart';
import '../utils/external_links.dart';
import '../widgets/contact_social_section.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<LanguageProvider>().locale.languageCode;
    final branches = context.watch<BranchProvider>().branches;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Restaurant Profile'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const _RestaurantHero(),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.text('Language'),
                icon: Icons.language_rounded,
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.text('Choose app language')),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment<String>(
                            value: 'en',
                            label: Text(context.l10n.text('English')),
                          ),
                          ButtonSegment<String>(
                            value: 'ar',
                            label: Text(context.l10n.text('Arabic')),
                          ),
                        ],
                        selected: {languageCode},
                        onSelectionChanged: (selection) => context
                            .read<LanguageProvider>()
                            .setLanguageCode(selection.first),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.text('About the Restaurant'),
                icon: Icons.restaurant_rounded,
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    context.l10n.text(
                      'Authentic Italian pasta with the warmth of Saudi hospitality. '
                      'Hail, since 2020.',
                    ),
                    style: Theme.of(
                      context,
                    ).textTheme.bodyLarge?.copyWith(height: 1.55),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.text('Branches & Locations'),
                icon: Icons.location_on_rounded,
              ),
              const SizedBox(height: 10),
              ...branches.expand(
                (branch) => [
                  _BranchCard(branch: branch),
                  const SizedBox(height: 10),
                ],
              ),
              const SizedBox(height: 14),
              _SectionHeading(
                title: context.l10n.text('Contact & Social Media'),
                icon: Icons.share_rounded,
              ),
              const SizedBox(height: 10),
              const ContactSocialSection(showTitle: false),
              const SizedBox(height: 24),
              Card(
                color: AppColors.secondary,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.text('Contact the restaurant'),
                        style: Theme.of(
                          context,
                        ).textTheme.titleLarge?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.l10n.text(
                          'Call or message the Al-Nuqra branch for help.',
                        ),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: branches.isEmpty
                                  ? null
                                  : () => openExternalLink(
                                      context,
                                      branches.first.phoneUri,
                                    ),
                              icon: const Icon(Icons.phone_rounded),
                              label: Text(context.l10n.text('Call Al-Nuqra')),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.secondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: branches.isEmpty
                                  ? null
                                  : () => openExternalLink(
                                      context,
                                      branches.first.whatsappUri(
                                        arabic: context.l10n.isArabic,
                                      ),
                                    ),
                              icon: const Icon(Icons.chat_rounded),
                              label: Text(
                                context.l10n.text('WhatsApp Al-Nuqra'),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.text('My orders'),
                icon: Icons.receipt_long_rounded,
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x1AC73424),
                    child: Icon(
                      Icons.delivery_dining_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(context.l10n.text('Track and reorder')),
                  subtitle: Text(
                    context.l10n.text(
                      'See where your order is, or order a past one again',
                    ),
                  ),
                  trailing: Icon(
                    context.l10n.isArabic
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => Navigator.of(context).pushNamed('/my-orders'),
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.text('Your ratings'),
                icon: Icons.star_rounded,
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x1AC73424),
                    child: Icon(
                      Icons.star_outline_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(context.l10n.text('Rate your dishes')),
                  subtitle: Text(
                    context.l10n.text(
                      'Tell us how the dishes you ordered tasted',
                    ),
                  ),
                  trailing: Icon(
                    context.l10n.isArabic
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => Navigator.of(context).pushNamed('/rate-dishes'),
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeading(
                title: context.l10n.isArabic ? 'للموظفين' : 'Staff access',
                icon: Icons.admin_panel_settings_rounded,
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x1AC73424),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    context.l10n.isArabic
                        ? 'دخول إدارة المطعم'
                        : 'Restaurant admin',
                  ),
                  subtitle: Text(
                    context.l10n.isArabic
                        ? 'إدارة الطلبات والقائمة والفروع'
                        : 'Manage orders, menu, and branches',
                  ),
                  trailing: Icon(
                    context.l10n.isArabic
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => Navigator.of(context).pushNamed('/admin'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestaurantHero extends StatelessWidget {
  const _RestaurantHero();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Image.asset(
                  'assets/logo.jpg',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.restaurant_rounded,
                    color: AppColors.primary,
                    size: 34,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.text('Sparita Pasta'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.l10n.text(
                      'Authentic Italian pasta, Saudi hospitality.',
                    ),
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeading({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ],
    );
  }
}

class _BranchCard extends StatelessWidget {
  final RestaurantBranch branch;

  const _BranchCard({required this.branch});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0x1AC73424),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.text(
                          branch.localizedName(context.l10n.isArabic),
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.text(
                          branch.localizedAddress(context.l10n.isArabic),
                        ),
                      ),
                      Text(
                        context.l10n.text(
                          branch.localizedOpeningHours(context.l10n.isArabic),
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(context.l10n.text(branch.phone)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => openExternalLink(context, branch.phoneUri),
                  icon: const Icon(Icons.phone_outlined),
                  label: Text(context.l10n.text('Call')),
                ),
                TextButton.icon(
                  onPressed: () => openExternalLink(
                    context,
                    branch.whatsappUri(arabic: context.l10n.isArabic),
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: Text(context.l10n.text('WhatsApp')),
                ),
                TextButton.icon(
                  onPressed: () => openExternalLink(context, branch.mapUri),
                  icon: const FaIcon(FontAwesomeIcons.mapLocationDot, size: 18),
                  label: Text(context.l10n.text('Google Maps')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
