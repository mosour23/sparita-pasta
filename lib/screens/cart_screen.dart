import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';
import '../widgets/food_item_image.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final TextEditingController _orderNotesController = TextEditingController();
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
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Your Cart'))),
      body: Consumer<CartProvider>(
        builder: (context, cart, child) => cart.items.isEmpty
            ? const _EmptyCart()
            : ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 32),
                children: [
                  ...cart.items.map(
                    (line) => _CartLine(
                      line: line,
                      notesController: _controllerFor(line),
                      onQuantityChanged: (quantity) =>
                          cart.updateQuantity(line.cartKey, quantity),
                      onNotesChanged: (notes) =>
                          cart.updateSpecialInstructions(line.cartKey, notes),
                      onRemove: () => cart.removeItem(line.cartKey),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _orderNotesController,
                    minLines: 3,
                    maxLines: 5,
                    onChanged: cart.updateOrderNotes,
                    decoration: InputDecoration(
                      labelText: context.l10n.text('Order notes'),
                      hintText: context.l10n.text('No onions, extra spicy'),
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: Consumer<CartProvider>(
        builder: (context, cart, child) => cart.items.isEmpty
            ? const SizedBox.shrink()
            : ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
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
                      minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.l10n.text('Total Price'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      SaudiFormatters.formatSar(
                                        cart.total,
                                        arabic: context.l10n.isArabic,
                                        arabicNumerals: context.l10n.isArabic,
                                      ),
                                      maxLines: 1,
                                      softWrap: false,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: AppColors.secondary,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(
                                    context,
                                  ).primaryColor.withOpacity(0.3),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                Navigator.of(context).pushNamed('/checkout');
                              },
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                context.l10n.text('Proceed to Checkout'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  final CartItem line;
  final TextEditingController notesController;
  final ValueChanged<int> onQuantityChanged;
  final ValueChanged<String> onNotesChanged;
  final VoidCallback onRemove;

  const _CartLine({
    required this.line,
    required this.notesController,
    required this.onQuantityChanged,
    required this.onNotesChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: FoodItemImage(
                    assetPath: line.item.imageAsset,
                    networkUrl: line.item.imageUrl,
                    width: 72,
                    height: 72,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.item.localizedName(context.l10n.isArabic),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        line.item.localizedDescription(context.l10n.isArabic),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (line.selectedOptions.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${context.l10n.text('Options')}: ${line.selectedOptions.map((option) => context.l10n.text(line.item.optionLabel(option, context.l10n.isArabic))).join(', ')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          SaudiFormatters.formatSar(
                            line.unitPrice,
                            arabic: context.l10n.isArabic,
                            arabicNumerals: context.l10n.isArabic,
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _QuantityButton(
                            icon: Icons.remove,
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              onQuantityChanged(line.quantity - 1);
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text('${line.quantity}'),
                          ),
                          _QuantityButton(
                            icon: Icons.add,
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              onQuantityChanged(line.quantity + 1);
                            },
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: onRemove,
                            tooltip: 'Remove item',
                            style: IconButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notesController,
              onChanged: onNotesChanged,
              decoration: InputDecoration(
                labelText: context.l10n.text('Instructions for this item'),
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _QuantityButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      tooltip: icon == Icons.remove ? 'Decrease quantity' : 'Increase quantity',
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.94, end: 1),
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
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
                        Icons.shopping_bag_outlined,
                        size: 38,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Your cart is empty',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add something delicious from the menu and it will appear here.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.restaurant_menu_rounded),
                      label: const Text('Browse Menu'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
