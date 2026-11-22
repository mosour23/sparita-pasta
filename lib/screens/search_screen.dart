import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/popular_item_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) => setState(() => _query = query);

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final items = catalog.items;
    final isArabic = context.l10n.isArabic;
    final normalizedQuery = _query.trim().toLowerCase();
    final categoryNames = {
      for (final category in catalog.categories)
        category.id: category.localizedName(isArabic).toLowerCase(),
    };
    final results = normalizedQuery.isEmpty
        ? items.take(0).toList()
        : items.where((item) {
            final searchableText = [
              item.name,
              item.localizedName(isArabic),
              item.description,
              item.localizedDescription(isArabic),
              categoryNames[item.categoryId] ?? '',
            ].join(' ').toLowerCase();
            return searchableText.contains(normalizedQuery);
          }).toList();
    final featuredItems = items
        .where((item) => item.isFeatured)
        .take(5)
        .toList();
    final popularItems = featuredItems.isNotEmpty
        ? featuredItems
        : items.take(5).toList();

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Search dishes'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: context.l10n.text('Search by dish name'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _controller.clear();
                          _search('');
                        },
                        icon: const Icon(Icons.clear_rounded),
                      ),
                filled: true,
                fillColor: AppColors.cardSurface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: normalizedQuery.isEmpty
                ? popularItems.isEmpty
                      ? Center(
                          child: Text(
                            context.l10n.text(
                              'Popular items will appear here when the menu is available.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          itemCount: popularItems.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  context.l10n.text('Popular Items'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              );
                            }
                            return PopularItemCard(
                              item: popularItems[index - 1],
                              englishOnly: false,
                            );
                          },
                        )
                : results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.search_off_rounded,
                              color: AppColors.primary,
                              size: 36,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            context.l10n.text('No dishes found'),
                            style: Theme.of(context).textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.l10n.text(
                              'Try another dish name or check your spelling.',
                            ),
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => PopularItemCard(
                      item: results[index],
                      englishOnly: false,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
