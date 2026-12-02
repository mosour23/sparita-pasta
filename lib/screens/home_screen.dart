import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/category_model.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';
import '../widgets/category_chip_list.dart';
import '../widgets/chef_picks_section.dart';
import '../widgets/dish_card_skeleton.dart';
import '../widgets/loyalty_points_card.dart';
import '../widgets/popular_item_card.dart';
import '../widgets/food_item_options_sheet.dart';

/// Phase 1 deliverable: the Home Screen.
///
/// Layout order (top to bottom):
/// 1. Header with restaurant branding and the main navigation actions
/// 2. Chef's Picks from Sparita's live menu
/// 3. Loyalty & Rewards dashboard card
/// 4. Horizontal category scroll
/// 5. Vertical "Popular Items" list
///
/// Built with a single CustomScrollView/Slivers so the whole screen
/// scrolls as one unit (no nested-scroll jank), and every section is
/// wrapped for responsiveness across phone sizes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.showBottomNavigationBar = true});

  final bool showBottomNavigationBar;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _selectedCategoryId;
  bool _showMenuSkeleton = true;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showMenuSkeleton = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool compactBar = MediaQuery.sizeOf(context).width < 420;
    final catalog = context.watch<CatalogProvider>();
    final List<CategoryModel> categories = catalog.categories;
    final List<FoodItemModel> allItems = catalog.items;
    final List<FoodItemModel> chefPicks = allItems
        .where((item) => item.isFeatured)
        .toList();
    final List<FoodItemModel> popularItems = _selectedCategoryId == null
        ? allItems
        : allItems
              .where((item) => item.categoryId == _selectedCategoryId)
              .toList();
    final cart = context.watch<CartProvider>();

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
            if (!compactBar) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Text('Sparita Pasta', overflow: TextOverflow.ellipsis),
              ),
            ],
          ],
        ),
        actions: [
          _CartButton(itemCount: cart.itemCount),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: () => Navigator.of(context).pushNamed('/profile'),
            tooltip: 'Restaurant profile and support',
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () => Navigator.of(context).pushNamed('/admin'),
            tooltip: 'Restaurant admin',
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: const Icon(Icons.admin_panel_settings_outlined),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomScrollView(
              slivers: [
                if (catalog.loadError != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: MaterialBanner(
                        content: const Text(
                          'Could not load the live menu; showing demo items.',
                        ),
                        leading: const Icon(Icons.cloud_off_outlined),
                        actions: [
                          TextButton(
                            onPressed: catalog.load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Text(
                      'What are you craving today?',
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
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _ReservationShortcut(
                      onTap: () =>
                          Navigator.of(context).pushNamed('/reservation'),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // ---------- Categories ----------
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _SectionHeader(
                      title: 'Categories',
                      onSeeAll: () =>
                          setState(() => _selectedCategoryId = null),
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
                      onCategorySelected: (category) {
                        HapticFeedback.lightImpact();
                        setState(() => _selectedCategoryId = category.id);
                      },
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
                      title: 'Menu',
                      onSeeAll: () =>
                          setState(() => _selectedCategoryId = null),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: catalog.isLoading || _showMenuSkeleton
                      ? SliverList.separated(
                          itemCount: 4,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 16),
                          itemBuilder: (_, __) => const DishCardSkeleton(),
                        )
                      : SliverList.separated(
                          itemCount: popularItems.isEmpty
                              ? 1
                              : popularItems.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            if (popularItems.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Text(
                                  'No menu items in this category yet.',
                                  style: TextStyle(color: Colors.grey),
                                  textAlign: TextAlign.center,
                                ),
                              );
                            }
                            final FoodItemModel item = popularItems[index];
                            return PopularItemCard(
                              item: item,
                              onTap: () =>
                                  showFoodItemOptionsSheet(context, item),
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
                SliverPadding(
                  padding: EdgeInsets.only(
                    bottom: cart.itemCount > 0 ? 96 : 40,
                  ),
                  sliver: const SliverToBoxAdapter(child: SizedBox.shrink()),
                ),
              ],
            ),
            if (!widget.showBottomNavigationBar && cart.itemCount > 0)
              PositionedDirectional(
                start: 16,
                end: 16,
                bottom: 12,
                child: _ViewCartBar(
                  itemCount: cart.itemCount,
                  total: cart.total,
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: widget.showBottomNavigationBar
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cart.itemCount > 0)
                  _ViewCartBar(itemCount: cart.itemCount, total: cart.total),
                const _GlassBottomNavigationBar(),
              ],
            )
          : null,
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
            'See all',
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
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.subtle.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.subtle),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search dishes, categories...',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.subtle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReservationShortcut extends StatelessWidget {
  const _ReservationShortcut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.event_available_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reserve a table',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Choose a time and guest count',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: AppColors.secondary,
              ),
            ],
          ),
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
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.of(context).pushNamed('/cart'),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.subtle.withOpacity(0.35)),
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                color: AppColors.secondary,
                size: 22,
              ),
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

class _ViewCartBar extends StatelessWidget {
  const _ViewCartBar({required this.itemCount, required this.total});

  final int itemCount;
  final double total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.8)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).pushNamed('/cart'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.shopping_bag_outlined,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'View Cart',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          SaudiFormatters.formatSar(
                            total,
                            arabic: context.l10n.isArabic,
                            arabicNumerals: context.l10n.isArabic,
                          ),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassBottomNavigationBar extends StatelessWidget {
  const _GlassBottomNavigationBar();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.7),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.8)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: NavigationBar(
              height: 80,
              backgroundColor: Colors.transparent,
              elevation: 0,
              indicatorColor: AppColors.primary.withOpacity(0.12),
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: 0,
              onDestinationSelected: (index) {
                HapticFeedback.lightImpact();
                switch (index) {
                  case 1:
                    Navigator.of(context).pushNamed('/search');
                  case 2:
                    Navigator.of(context).pushNamed('/reservation');
                  case 3:
                    Navigator.of(context).pushNamed('/profile');
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.restaurant_menu_outlined),
                  selectedIcon: Icon(Icons.restaurant_menu_rounded),
                  label: 'Menu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_outlined),
                  selectedIcon: Icon(Icons.event_available_rounded),
                  label: 'Reserve',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
