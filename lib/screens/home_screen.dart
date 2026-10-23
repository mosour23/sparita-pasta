import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../widgets/category_chip_list.dart';
import '../widgets/chef_picks_section.dart';
import '../widgets/loyalty_points_card.dart';
import '../widgets/popular_item_card.dart';
import '../widgets/food_item_options_sheet.dart';

/// Phase 1 deliverable: the Home Screen.
///
/// Layout order (top to bottom):
/// 1. Welcoming header (greeting + avatar + notification icon)
/// 2. Chef's Picks from Sparita's live menu
/// 3. Loyalty & Rewards dashboard card
/// 4. Horizontal category scroll
/// 5. Vertical "Popular Items" list
///
/// Built with a single CustomScrollView/Slivers so the whole screen
/// scrolls as one unit (no nested-scroll jank), and every section is
/// wrapped for responsiveness across phone sizes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final List<CategoryModel> categories = catalog.categories;
    final List<FoodItemModel> allItems = catalog.items;
    final List<FoodItemModel> chefPicks =
        allItems.where((item) => item.isFeatured).toList();
    final List<FoodItemModel> popularItems = _selectedCategoryId == null
        ? allItems
        : allItems
            .where((item) => item.categoryId == _selectedCategoryId)
            .toList();
    final int cartItemCount = context.watch<CartProvider>().itemCount;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Image.asset(
              'assets/logo.jpg',
              height: 35,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.restaurant_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.text('Sparita Pasta'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          _CartButton(itemCount: cartItemCount),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: () => Navigator.of(context).pushNamed('/profile'),
            tooltip: context.l10n.text('Restaurant profile and support'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () => Navigator.of(context).pushNamed('/admin'),
            tooltip: 'Restaurant admin',
            icon: const Icon(Icons.admin_panel_settings_outlined),
          ),
          _NotificationButton(onTap: () {}),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            if (catalog.loadError != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: MaterialBanner(
                    content: Text(context.l10n.isArabic
                        ? 'تعذر تحميل القائمة؛ يتم عرض بيانات تجريبية.'
                        : 'Could not load the live menu; showing demo items.'),
                    leading: const Icon(Icons.cloud_off_outlined),
                    actions: [
                      TextButton(
                        onPressed: catalog.load,
                        child: Text(
                            context.l10n.isArabic ? 'إعادة المحاولة' : 'Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Text(
                  context.l10n.text('What are you craving today?'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),

            // ---------- Search bar ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _SearchField(
                  onTap: () => Navigator.of(context).pushNamed('/search'),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1AC73424),
                      child: Icon(
                        Icons.event_available_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    title: const Text('Book a Table'),
                    subtitle: const Text(
                      'Choose your date, time, and party size.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () =>
                        Navigator.of(context).pushNamed('/reservation'),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),

            // ---------- Categories ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _SectionHeader(
                  title: context.l10n.text('Categories'),
                  onSeeAll: () => setState(() => _selectedCategoryId = null),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: CategoryChipList(
                  categories: categories,
                  selectedCategoryId: _selectedCategoryId,
                  onCategorySelected: (category) =>
                      setState(() => _selectedCategoryId = category.id),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 26)),

            // Featured dishes follow search and category controls so the
            // full menu is quick to reach on first visit.
            SliverToBoxAdapter(
              child: ChefPicksSection(
                featuredItems: chefPicks,
                onViewAll: () => Navigator.of(context).pushNamed('/search'),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 26)),

            // ---------- Popular items ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _SectionHeader(
                  title: context.l10n.text('Menu Items'),
                  onSeeAll: () => setState(() => _selectedCategoryId = null),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.separated(
                itemCount: popularItems.isEmpty ? 1 : popularItems.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (popularItems.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        context.l10n.text(
                          'No popular items in this category yet.',
                        ),
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final FoodItemModel item = popularItems[index];
                  return PopularItemCard(
                    item: item,
                    onTap: () => showFoodItemOptionsSheet(context, item),
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: LoyaltyPointsCard(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }
}

/// Reusable "Section Title" + "See all" row used above each list.
class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;

  const _SectionHeader({required this.title, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        TextButton(
          onPressed: onSeeAll,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            context.l10n.text('See all'),
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

/// Search shortcut that opens the searchable menu.
class _SearchField extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchField({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.subtle.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.subtle),
              const SizedBox(width: 10),
              Text(
                context.l10n.text('Search dishes, categories...'),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.subtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  final VoidCallback onTap;
  const _NotificationButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardSurface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.subtle.withOpacity(0.35)),
          ),
          child: const Icon(Icons.notifications_none_rounded,
              color: AppColors.secondary, size: 22),
        ),
      ),
    );
  }
}

class _CartButton extends StatelessWidget {
  final int itemCount;

  const _CartButton({required this.itemCount});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: AppColors.cardSurface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).pushNamed('/cart'),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.subtle.withOpacity(0.35)),
              ),
              child: const Icon(Icons.shopping_bag_outlined,
                  color: AppColors.secondary, size: 22),
            ),
          ),
        ),
        if (itemCount > 0)
          Positioned(
            right: -2,
            top: -4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$itemCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
