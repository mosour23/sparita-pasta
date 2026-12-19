import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/food_item_model.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import 'dish_rating_badge.dart';
import 'food_item_image.dart';

Future<void> showFoodItemOptionsSheet(
  BuildContext context,
  FoodItemModel item,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => _FoodItemOptionsSheet(item: item),
  );
}

class _FoodItemOptionsSheet extends StatefulWidget {
  final FoodItemModel item;

  const _FoodItemOptionsSheet({required this.item});

  @override
  State<_FoodItemOptionsSheet> createState() => _FoodItemOptionsSheetState();
}

class _FoodItemOptionsSheetState extends State<_FoodItemOptionsSheet> {
  String? _pastaStyle;
  String? _sauce;
  final Set<String> _extras = {};
  final Map<String, Set<String>> _managedSelections = {};

  bool get _isPasta => widget.item.categoryId == 'cat_pasta';
  bool get _isDrink => widget.item.categoryId == 'cat_drinks';

  List<String> get _selectedOptions {
    if (_isDrink) return const <String>[];
    if (widget.item.usesManagedOptions) {
      return widget.item.optionGroups
          .expand((group) => _managedSelections[group.id] ?? const <String>{})
          .toList()
        ..sort();
    }
    return [
      if (_pastaStyle != null) _pastaStyle!,
      if (_sauce != null) _sauce!,
      ..._extras,
    ]..sort();
  }

  double get _selectedExtraPrice => _selectedOptions.fold<double>(
    0,
    (sum, optionId) => sum + widget.item.optionPrice(optionId),
  );

  bool get _selectionsAreValid =>
      _isDrink ||
      widget.item.optionGroups.every((group) {
        final count = (_managedSelections[group.id] ?? const <String>{}).length;
        final min = group.isRequired && group.minSelections == 0
            ? 1
            : group.minSelections;
        return count >= min && count <= group.maxSelections;
      });

  void _selectManagedChoice(
    FoodItemOptionGroup group,
    FoodItemOptionChoice choice,
    bool selected,
  ) {
    HapticFeedback.lightImpact();
    final current = Set<String>.of(_managedSelections[group.id] ?? const {});
    if (group.allowsMultiple) {
      if (selected && current.length < group.maxSelections) {
        current.add(choice.id);
      } else if (!selected) {
        current.remove(choice.id);
      }
    } else if (selected) {
      current
        ..clear()
        ..add(choice.id);
    } else if (!group.isRequired && group.minSelections == 0) {
      current.remove(choice.id);
    }
    setState(() => _managedSelections[group.id] = current);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: 20,
          end: 20,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Hero(
                    tag: 'dish_image_${item.id}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: FoodItemImage(
                        assetPath: item.imageAsset,
                        networkUrl: item.imageUrl,
                        width: 92,
                        height: 92,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.localizedName(arabic),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.localizedDescription(arabic),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (item.rating > 0) ...[
                          const SizedBox(height: 6),
                          DishRatingBadge(item: item),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          SaudiFormatters.formatSar(
                            item.price + _selectedExtraPrice,
                            arabic: arabic,
                          ),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: AppColors.secondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (!item.usesManagedOptions && !_isDrink)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Text(
                    l10n.text(
                      'Sample options for this demo. Availability and extra prices must be confirmed by the restaurant.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (item.usesManagedOptions && !_isDrink)
                ..._buildManagedOptions(item),
              if (!item.usesManagedOptions && !_isDrink && _isPasta) ...[
                const SizedBox(height: 18),
                _OptionGroup(
                  title: l10n.text('Pasta style'),
                  options: const ['Penne', 'Fettuccine', 'Spaghetti'],
                  selectedOption: _pastaStyle,
                  onSelected: (value) => setState(() => _pastaStyle = value),
                ),
                const SizedBox(height: 12),
                _OptionGroup(
                  title: l10n.text('Sauce preference'),
                  options: const ['Creamy sauce', 'Red sauce', 'Pesto sauce'],
                  selectedOption: _sauce,
                  onSelected: (value) => setState(() => _sauce = value),
                ),
              ],
              if (!item.usesManagedOptions && !_isDrink) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.text('Optional extras'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                ...const ['Extra cheese', 'Extra chicken', 'Extra shrimp'].map(
                  (extra) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(l10n.text(extra)),
                    value: _extras.contains(extra),
                    onChanged: (selected) {
                      HapticFeedback.lightImpact();
                      setState(() {
                        if (selected == true) {
                          _extras.add(extra);
                        } else {
                          _extras.remove(extra);
                        }
                      });
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _selectionsAreValid
                      ? () {
                          HapticFeedback.mediumImpact();
                          final messenger = ScaffoldMessenger.of(context);
                          final navigator = Navigator.of(context);
                          context.read<CartProvider>().addItem(
                            item,
                            selectedOptions: _selectedOptions,
                          );
                          Navigator.of(context).pop();
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.addedToCart(item.localizedName(arabic)),
                                ),
                                duration: const Duration(seconds: 3),
                                action: SnackBarAction(
                                  label: l10n.text('View Cart'),
                                  onPressed: () => navigator.pushNamed('/cart'),
                                ),
                              ),
                            );
                        }
                      : null,
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(
                    '${l10n.text('Add to Cart')} · ${SaudiFormatters.formatSar(item.price + _selectedExtraPrice, arabic: arabic)}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildManagedOptions(FoodItemModel item) {
    if (item.optionGroups.isEmpty) {
      return [
        const SizedBox(height: 12),
        Text(
          context.l10n.text('Options'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ];
    }
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    return [
      for (final group in item.optionGroups) ...[
        const SizedBox(height: 16),
        Text(
          '${group.localizedName(arabic)}${group.isRequired ? ' · ${l10n.text('Required')}' : ''}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (group.allowsMultiple)
          for (final choice in group.choices)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: (_managedSelections[group.id] ?? const <String>{})
                  .contains(choice.id),
              onChanged: (selected) =>
                  _selectManagedChoice(group, choice, selected == true),
              title: Text(choice.localizedLabel(arabic)),
              secondary: choice.priceDelta == 0
                  ? null
                  : Text(
                      SaudiFormatters.formatSarSigned(
                        choice.priceDelta,
                        arabic: arabic,
                      ),
                    ),
            )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in group.choices)
                ChoiceChip(
                  selected: (_managedSelections[group.id] ?? const <String>{})
                      .contains(choice.id),
                  onSelected: (selected) =>
                      _selectManagedChoice(group, choice, selected),
                  label: Text(
                    '${choice.localizedLabel(arabic)}${choice.priceDelta == 0 ? '' : ' (${SaudiFormatters.formatSarSigned(choice.priceDelta, arabic: arabic)})'}',
                  ),
                ),
            ],
          ),
      ],
    ];
  }
}

class _OptionGroup extends StatelessWidget {
  final String title;
  final List<String> options;
  final String? selectedOption;
  final ValueChanged<String> onSelected;

  const _OptionGroup({
    required this.title,
    required this.options,
    required this.selectedOption,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options
              .map(
                (option) => ChoiceChip(
                  label: Text(context.l10n.text(option)),
                  selected: selectedOption == option,
                  onSelected: (_) {
                    HapticFeedback.lightImpact();
                    onSelected(option);
                  },
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
