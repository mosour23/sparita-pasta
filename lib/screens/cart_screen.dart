import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/saudi_formatters.dart';
import '../utils/vat.dart';
import '../widgets/food_item_image.dart';
import '../widgets/section_header.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final TextEditingController _orderNotesController =
      TextEditingController(text: context.read<CartProvider>().orderNotes);
  final Map<String, TextEditingController> _itemNoteControllers = {};

  @override
  void dispose() {
    _orderNotesController.dispose();
    for (final TextEditingController controller
        in _itemNoteControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(CartItem line) {
    return _itemNoteControllers.putIfAbsent(
      line.cartKey,
      () => TextEditingController(text: line.specialInstructions),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('Your Cart'))),
      body: cart.items.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: StatusMessage(
                  icon: Icons.shopping_bag_outlined,
                  title: l10n.text('Your cart is empty'),
                  message: l10n.text(
                    'Add something delicious from the menu and it will appear here.',
                  ),
                  actionLabel: l10n.text('Browse Menu'),
                  actionIcon: Icons.restaurant_menu_rounded,
                  onAction: () => Navigator.of(context).maybePop(),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.sm,
                    AppSpacing.page,
                    AppSpacing.xxl,
                  ),
                  children: [
                    for (final line in cart.items) ...[
                      _CartLine(
                        key: ValueKey(line.cartKey),
                        line: line,
                        notesController: _controllerFor(line),
                        onQuantityChanged: (quantity) =>
                            cart.updateQuantity(line.cartKey, quantity),
                        onNotesChanged: (notes) =>
                            cart.updateSpecialInstructions(line.cartKey, notes),
                        onRemove: () => _removeLine(cart, line),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    SectionHeader(
                      title: l10n.text('Kitchen Notes / Special Instructions'),
                      icon: Icons.edit_note_rounded,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _orderNotesController,
                      minLines: 2,
                      maxLines: 4,
                      onChanged: cart.updateOrderNotes,
                      decoration: InputDecoration(
                        hintText: l10n.text('No onions, extra spicy'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    _CartSummary(
                      itemCount: cart.itemCount,
                      subtotal: cart.subtotal,
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : _CheckoutBar(total: cart.total),
    );
  }

  void _removeLine(CartProvider cart, CartItem line) {
    final l10n = context.l10n;
    final int quantity = line.quantity;
    final List<String> options = line.selectedOptions;
    final String notes = line.specialInstructions;
    cart.removeItem(line.cartKey);
    _itemNoteControllers.remove(line.cartKey)?.dispose();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          l10n.isArabic
              ? 'تمت إزالة ${line.item.localizedName(true)}'
              : '${line.item.name} removed',
        ),
        action: SnackBarAction(
          label: l10n.text('Undo'),
          onPressed: () {
            cart.addItem(line.item, selectedOptions: options);
            final CartItem restored = cart.items.last;
            cart.updateQuantity(restored.cartKey, quantity);
            if (notes.isNotEmpty) {
              cart.updateSpecialInstructions(restored.cartKey, notes);
            }
          },
        ),
      ),
    );
  }
}

class _CartLine extends StatefulWidget {
  final CartItem line;
  final TextEditingController notesController;
  final ValueChanged<int> onQuantityChanged;
  final ValueChanged<String> onNotesChanged;
  final VoidCallback onRemove;

  const _CartLine({
    super.key,
    required this.line,
    required this.notesController,
    required this.onQuantityChanged,
    required this.onNotesChanged,
    required this.onRemove,
  });

  @override
  State<_CartLine> createState() => _CartLineState();
}

class _CartLineState extends State<_CartLine> {
  late bool _showNotes = widget.line.specialInstructions.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    final CartItem line = widget.line;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  child: FoodItemImage(
                    assetPath: line.item.imageAsset,
                    networkUrl: line.item.imageUrl,
                    width: 72,
                    height: 72,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.item.localizedName(arabic),
                        style: textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (line.selectedOptions.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          line.selectedOptions
                              .map(
                                (option) => l10n.text(
                                  line.item.optionLabel(option, arabic),
                                ),
                              )
                              .join(arabic ? '، ' : ', '),
                          style: textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        SaudiFormatters.formatSar(
                          line.unitPrice,
                          arabic: arabic,
                        ),
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: widget.onRemove,
                  tooltip: l10n.text('Remove item'),
                  color: AppColors.textMuted,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                _QuantityStepper(
                  quantity: line.quantity,
                  onChanged: (quantity) {
                    HapticFeedback.lightImpact();
                    widget.onQuantityChanged(quantity);
                  },
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: _showNotes
                      ? const SizedBox.shrink()
                      : Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => setState(() => _showNotes = true),
                            icon: const Icon(Icons.edit_note_rounded, size: 20),
                            label: Text(
                              l10n.text('Add note'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        SaudiFormatters.formatSar(line.total, arabic: arabic),
                        maxLines: 1,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_showNotes) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: widget.notesController,
                onChanged: widget.onNotesChanged,
                decoration: InputDecoration(
                  labelText: l10n.text('Special instructions'),
                  isDense: true,
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  final int quantity;
  final ValueChanged<int> onChanged;

  const _QuantityStepper({required this.quantity, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.text('Decrease quantity'),
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged(quantity - 1),
            icon: Icon(
              quantity <= 1 ? Icons.delete_outline_rounded : Icons.remove,
              size: 18,
            ),
          ),
          SizedBox(
            width: 24,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          IconButton(
            tooltip: l10n.text('Increase quantity'),
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged(quantity + 1),
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  final int itemCount;
  final double subtotal;

  const _CartSummary({required this.itemCount, required this.subtotal});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final VatBreakdown vat = VatBreakdown.fromInclusiveTotal(subtotal);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Column(
        children: [
          _CartSummaryLine(
            label: l10n.isArabic
                ? '${l10n.text('Subtotal excl. VAT')} ($itemCount)'
                : 'Subtotal excl. VAT ($itemCount ${itemCount == 1 ? 'item' : 'items'})',
            amount: vat.totalExclVat,
          ),
          _CartSummaryLine(label: l10n.text('VAT 15%'), amount: vat.vat),
          const Divider(height: AppSpacing.lg),
          _CartSummaryLine(
            label: l10n.text('Total incl. VAT'),
            amount: vat.totalInclVat,
            emphasized: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${l10n.text('Prices include 15% VAT.')} ${l10n.text('Delivery fees and promo codes are added at checkout.')}',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CartSummaryLine extends StatelessWidget {
  const _CartSummaryLine({
    required this.label,
    required this.amount,
    this.emphasized = false,
  });

  final String label;
  final double amount;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: emphasized ? textTheme.titleSmall : textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Text(
                SaudiFormatters.formatSar(
                  amount,
                  arabic: context.l10n.isArabic,
                ),
                textAlign: TextAlign.end,
                style: emphasized
                    ? textTheme.titleSmall?.copyWith(color: AppColors.secondary)
                    : textTheme.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  final double total;

  const _CheckoutBar({required this.total});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.md,
          AppSpacing.page,
          AppSpacing.md,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: FilledButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.of(context).pushNamed('/checkout');
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.text('Proceed to Checkout'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(SaudiFormatters.formatSar(total, arabic: l10n.isArabic)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
