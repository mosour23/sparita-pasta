import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import '../widgets/category_chip_list.dart';
import '../widgets/chef_picks_section.dart';
import '../widgets/delivery_apps_section.dart';
import '../widgets/dish_card_skeleton.dart';
import '../widgets/flash_deals_section.dart';
import '../widgets/offers_card.dart';
import '../widgets/popular_item_card.dart';
import '../widgets/section_header.dart';
import 'restaurant_tab_shell.dart';

/// Customer Home: greeting, search, reservation shortcut, Chef's Picks,
/// a filterable menu list and the loyalty card.
///
/// Built as one CustomScrollView so the whole screen scrolls as a unit.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final catalog = context.watch<CatalogProvider>();
    final cart = context.watch<CartProvider>();
    final List<FoodItemModel> allItems = catalog.items;
    final List<FoodItemModel> flashDeals = allItems
        .where((item) => item.isDeal)
        .toList();
    final List<FoodItemModel> chefPicks = allItems
        .where((item) => item.isFeatured)
        .toList();
    final List<FoodItemModel> menuItems = _selectedCategoryId == null
        ? allItems
        : allItems
              .where((item) => item.categoryId == _selectedCategoryId)
              .toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.page,
        toolbarHeight: 64,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: Image.asset(
                'assets/logo.jpg',
                height: 40,
                width: 40,
                fit: BoxFit.cover,
                semanticLabel: l10n.text('Sparita Pasta'),
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.restaurant_rounded,
                  color: AppColors.primary,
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
                    l10n.text('Sparita Pasta'),
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    l10n.text('Fresh pasta & pizza in Hail'),
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Kept for quick demos; staff can also reach it from Profile.
          IconButton(
            tooltip: l10n.isArabic ? 'دخول إدارة المطعم' : 'Restaurant admin',
            color: AppColors.textMuted,
            onPressed: () => Navigator.of(context).pushNamed('/admin'),
            icon: const Icon(Icons.admin_panel_settings_outlined),
          ),
          const SizedBox(width: AppSpacing.xs),
          CartIconButton(itemCount: cart.itemCount),
          const SizedBox(width: AppSpacing.lg),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: CustomScrollView(
            slivers: [
              if (catalog.loadError != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: MaterialBanner(
                      content: Text(
                        l10n.text(
                          'Could not load the live menu; showing demo items.',
                        ),
                      ),
                      leading: const Icon(Icons.cloud_off_outlined),
                      actions: [
                        TextButton(
                          onPressed: catalog.load,
                          child: Text(l10n.text('Retry')),
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.sm,
                    AppSpacing.page,
                    AppSpacing.lg,
                  ),
                  child: Text(
                    l10n.text('What are you craving today?'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  child: _SearchShortcut(
                    onTap: () =>
                        openTabOrRoute(context, AppTab.menu, '/search'),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  child: _ReservationShortcut(
                    onTap: () =>
                        openTabOrRoute(context, AppTab.reserve, '/reservation'),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
                  child: DeliveryAppsSection(
                    padding: EdgeInsets.only(top: AppSpacing.md),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.section),
              ),
              if (flashDeals.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: FlashDealsSection(
                    flashDeals: flashDeals,
                    onViewAll: () =>
                        openTabOrRoute(context, AppTab.menu, '/search'),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.section),
                ),
              ],
              SliverToBoxAdapter(
                child: ChefPicksSection(
                  featuredItems: chefPicks,
                  onViewAll: () =>
                      openTabOrRoute(context, AppTab.menu, '/search'),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.section),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  child: SectionHeader(title: l10n.text('Menu')),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),
              SliverToBoxAdapter(
                child: CategoryChipList(
                  categories: catalog.categories,
                  selectedCategoryId: _selectedCategoryId,
                  onSelected: (id) => setState(() => _selectedCategoryId = id),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                sliver: catalog.isLoading
                    ? SliverList.separated(
                        itemCount: 4,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (_, __) => const DishCardSkeleton(),
                      )
                    : menuItems.isEmpty
                    ? SliverToBoxAdapter(
                        child: StatusMessage(
                          icon: Icons.no_meals_outlined,
                          title: l10n.text('Nothing here yet'),
                          message: l10n.text(
                            'No menu items in this category yet.',
                          ),
                          actionLabel: l10n.text('Show all dishes'),
                          onAction: () =>
                              setState(() => _selectedCategoryId = null),
                        ),
                      )
                    : SliverList.separated(
                        itemCount: menuItems.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) =>
                            PopularItemCard(item: menuItems[index]),
                      ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.section),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
                  child: OffersCard(),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: cart.itemCount > 0
          ? ViewCartBar(itemCount: cart.itemCount, total: cart.total)
          : null,
    );
  }
}

/// Search shortcut that opens the Menu tab.
class _SearchShortcut extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchShortcut({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.text('Search dishes, categories...'),
      excludeSemantics: true,
      child: Material(
        color: AppColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: const BorderSide(color: AppColors.outline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, color: AppColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.l10n.text('Search dishes, categories...'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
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
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [AppColors.secondary, AppColors.primary],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: const Icon(
                    Icons.event_available_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.text('Reserve a table'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.text('Choose a time and guest count'),
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bag icon with a count badge that opens the cart.
class CartIconButton extends StatelessWidget {
  final int itemCount;

  const CartIconButton({super.key, required this.itemCount});

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: context.l10n.text('Your Cart'),
      onPressed: () => _openCart(context),
      style: IconButton.styleFrom(
        side: const BorderSide(color: AppColors.outline),
        backgroundColor: AppColors.cardSurface,
      ),
      icon: Badge(
        isLabelVisible: itemCount > 0,
        backgroundColor: AppColors.primary,
        label: Text('$itemCount'),
        child: const Icon(
          Icons.shopping_bag_outlined,
          color: AppColors.secondary,
        ),
      ),
    );
  }
}

/// Sticky bar shown while the cart has items.
class ViewCartBar extends StatelessWidget {
  const ViewCartBar({super.key, required this.itemCount, required this.total});

  final int itemCount;
  final double total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Material(
          color: AppColors.primary,
          elevation: 6,
          shadowColor: AppColors.primary.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            onTap: () => _openCart(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$itemCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      l10n.text('View Cart'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    SaudiFormatters.formatSar(total, arabic: l10n.isArabic),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void _openCart(BuildContext context) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  Navigator.of(context).pushNamed('/cart');
}
