import 'package:flutter/material.dart';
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
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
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
                  Text(
                    context.l10n.text('Kitchen Notes / Special Instructions'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _orderNotesController,
                    minLines: 3,
                    maxLines: 5,
                    onChanged: cart.updateOrderNotes,
                    decoration: InputDecoration(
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
            : Material(
                elevation: 8,
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(
                  minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.l10n.text('Total Price'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            SaudiFormatters.formatSar(
                              cart.total,
                              arabic: context.l10n.isArabic,
                            ),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: AppColors.secondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/checkout'),
                          icon: Icon(
                            context.l10n.isArabic
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(context.l10n.text('Proceed to Checkout')),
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
                  borderRadius: BorderRadius.circular(12),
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
                        context.l10n.text(
                          line.item.localizedName(context.l10n.isArabic),
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.text(
                          line.item.localizedDescription(context.l10n.isArabic),
                        ),
                        style: Theme.of(context).textTheme.bodyMedium,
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
                      Text(
                        SaudiFormatters.formatSar(
                          line.unitPrice,
                          arabic: context.l10n.isArabic,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _QuantityButton(
                            icon: Icons.remove,
                            onPressed: () =>
                                onQuantityChanged(line.quantity - 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text('${line.quantity}'),
                          ),
                          _QuantityButton(
                            icon: Icons.add,
                            onPressed: () =>
                                onQuantityChanged(line.quantity + 1),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: onRemove,
                            tooltip: context.l10n.text('Remove item'),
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
                labelText: context.l10n.text('Special instructions'),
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
      icon: Icon(icon, size: 18),
      visualDensity: VisualDensity.compact,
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
                      context.l10n.text('Your cart is empty'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.text(
                        'Add something delicious from the menu and it will appear here.',
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.restaurant_menu_rounded),
                      label: Text(context.l10n.text('Browse Menu')),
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
