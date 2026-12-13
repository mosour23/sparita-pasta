import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/category_chip_list.dart';
import '../widgets/dish_card_skeleton.dart';
import '../widgets/popular_item_card.dart';
import '../widgets/section_header.dart';
import 'home_screen.dart' show CartIconButton, ViewCartBar;

/// Returns the menu items that match [query] and [categoryId].
///
/// The query is matched case-insensitively against English and Arabic names,
/// descriptions and the category name.
List<FoodItemModel> filterMenuItems(
  List<FoodItemModel> items, {
  String query = '',
  String? categoryId,
  Map<String, String> categoryNames = const {},
  bool arabic = false,
}) {
  final String normalized = query.trim().toLowerCase();
  return items.where((item) {
    if (categoryId != null && item.categoryId != categoryId) return false;
    if (normalized.isEmpty) return true;
    final String searchable = [
      item.name,
      item.localizedName(arabic),
      item.description,
      item.localizedDescription(arabic),
      categoryNames[item.categoryId] ?? '',
    ].join(' ').toLowerCase();
    return searchable.contains(normalized);
  }).toList();
}

/// The Menu tab: the full menu with search and category filters.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  String? _categoryId;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _controller.clear();
    setState(() {
      _query = '';
      _categoryId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final catalog = context.watch<CatalogProvider>();
    final cart = context.watch<CartProvider>();
    final bool arabic = l10n.isArabic;
    final Map<String, String> categoryNames = {
      for (final category in catalog.categories)
        category.id: category.localizedName(arabic),
    };
    final List<FoodItemModel> results = filterMenuItems(
      catalog.items,
      query: _query,
      categoryId: _categoryId,
      categoryNames: {
        for (final entry in categoryNames.entries)
          entry.key: entry.value.toLowerCase(),
      },
      arabic: arabic,
    );
    final bool filtering = _query.trim().isNotEmpty || _categoryId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.text('Menu')),
        actions: [
          CartIconButton(itemCount: cart.itemCount),
          const SizedBox(width: AppSpacing.lg),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.md,
                ),
                child: TextField(
                  controller: _controller,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.text('Search dishes, categories...'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.text('Clear search'),
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              CategoryChipList(
                categories: catalog.categories,
                selectedCategoryId: _categoryId,
                onSelected: (id) => setState(() => _categoryId = id),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                child: SectionHeader(
                  title: filtering
                      ? l10n.text('Results')
                      : l10n.text('All dishes'),
                  actionLabel: filtering ? l10n.text('Clear filters') : null,
                  onAction: filtering ? _clearFilters : null,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: _buildList(context, catalog, results)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: cart.itemCount > 0
          ? ViewCartBar(itemCount: cart.itemCount, total: cart.total)
          : null,
    );
  }

  Widget _buildList(
    BuildContext context,
    CatalogProvider catalog,
    List<FoodItemModel> results,
  ) {
    final l10n = context.l10n;
    const EdgeInsets padding = EdgeInsets.fromLTRB(
      AppSpacing.page,
      AppSpacing.xs,
      AppSpacing.page,
      AppSpacing.xxl,
    );
    if (catalog.isLoading) {
      return ListView.separated(
        padding: padding,
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (_, __) => const DishCardSkeleton(),
      );
    }
    if (results.isEmpty) {
      return SingleChildScrollView(
        padding: padding,
        child: StatusMessage(
          icon: Icons.search_off_rounded,
          title: l10n.text('No dishes found'),
          message: l10n.text('Try another word or category.'),
          actionLabel: l10n.text('Clear filters'),
          onAction: _clearFilters,
        ),
      );
    }
    return ListView.separated(
      padding: padding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: results.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => PopularItemCard(item: results[index]),
    );
  }
}
