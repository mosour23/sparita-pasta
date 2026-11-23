import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/restaurant_branch.dart';
import '../providers/cart_provider.dart';
import '../providers/branch_provider.dart';
import '../providers/loyalty_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../utils/external_links.dart';
import '../utils/saudi_formatters.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController =
      TextEditingController();
  final TextEditingController _deliveryAddressController =
      TextEditingController();
  final TextEditingController _deliveryAreaController = TextEditingController();
  final TextEditingController _carTypeController = TextEditingController();
  final TextEditingController _carColorController = TextEditingController();
  final TextEditingController _licensePlateController = TextEditingController();
  final TextEditingController _promoCodeController = TextEditingController();

  static const String _demoPromoCode = 'DEMO10';
  String? _appliedPromoCode;
  String? _promoStatusMessage;

  String _deliveryMethod = 'Delivery';
  String _selectedBranchId = restaurantBranches.first.id;
  String _paymentMethod = 'Cash on Delivery';

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _deliveryAddressController.dispose();
    _deliveryAreaController.dispose();
    _carTypeController.dispose();
    _carColorController.dispose();
    _licensePlateController.dispose();
    _promoCodeController.dispose();
    super.dispose();
  }

  String? _required(BuildContext context, String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.l10n.text('Required');
    }
    return null;
  }

  void _applyPromoCode() {
    final code = _promoCodeController.text.trim().toUpperCase();
    final l10n = context.l10n;
    setState(() {
      if (code == _demoPromoCode) {
        _appliedPromoCode = _demoPromoCode;
        _promoStatusMessage = l10n.text(
          'DEMO10 applied: SAR 10 off this demo order.',
        );
      } else {
        _appliedPromoCode = null;
        _promoStatusMessage = code.isEmpty
            ? l10n.text('Enter a promo code first.')
            : l10n.text('Invalid demo code. Try DEMO10.');
      }
    });
  }

  double _promoDiscountFor(double subtotal, double rewardDiscount) {
    if (_appliedPromoCode != _demoPromoCode) return 0;
    final remaining = (subtotal - rewardDiscount)
        .clamp(0.0, subtotal)
        .toDouble();
    return remaining < 10 ? remaining : 10;
  }

  Future<void> _placeOrder() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final CartProvider cart = context.read<CartProvider>();
    final LoyaltyProvider loyalty = context.read<LoyaltyProvider>();
    final branches = context.read<BranchProvider>().branches;
    if (branches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.text('No active branch is available.')),
        ),
      );
      return;
    }
    final branch = branches.firstWhere(
      (candidate) => candidate.id == _selectedBranchId,
      orElse: () => branches.first,
    );
    final orderedItems = List<CartItem>.of(cart.items);
    final orderNotes = cart.orderNotes.trim();
    final createdAt = DateTime.now();
    final orderId = 'demo_${createdAt.microsecondsSinceEpoch}';
    final reference = 'DEMO-${createdAt.microsecondsSinceEpoch}';
    final subtotal = cart.total;
    final rewardDiscount = loyalty.discountForSubtotal(subtotal);
    final promoDiscount = _promoDiscountFor(subtotal, rewardDiscount);
    final discount = rewardDiscount + promoDiscount;
    final total = subtotal - discount;
    final deliveryAddress = _deliveryMethod == 'Delivery'
        ? _deliveryAddressController.text.trim()
        : null;
    final deliveryArea = _deliveryMethod == 'Delivery'
        ? _deliveryAreaController.text.trim()
        : null;
    final order = <String, dynamic>{
      'id': orderId,
      'order_number': reference,
      'status': 'pending',
      'fulfillment_type': _deliveryMethod,
      'customer_name': _customerNameController.text.trim(),
      'customer_phone': _customerPhoneController.text.trim(),
      'delivery_address': deliveryAddress == null
          ? null
          : '$deliveryAddress, $deliveryArea',
      'delivery_details': <String, dynamic>{
        'method': _deliveryMethod,
        if (deliveryAddress != null) 'address': deliveryAddress,
        if (deliveryArea != null) 'area': deliveryArea,
        if (_deliveryMethod == 'Car Pickup') ...{
          'car_type': _carTypeController.text.trim(),
          'car_color': _carColorController.text.trim(),
          'license_plate': _licensePlateController.text.trim(),
        },
        if (_deliveryMethod == 'Personal Pickup')
          'pickup_location': branch.localizedAddress(false),
      },
      'branch_id': branch.id,
      'branch_name': branch.localizedName(false),
      'branch_address': branch.localizedAddress(false),
      'payment_method': _paymentMethod,
      'order_notes': orderNotes,
      'created_at': createdAt.toIso8601String(),
      'subtotal_sar': subtotal,
      'discount_sar': discount,
      'promo_code': _appliedPromoCode,
      'promo_discount_sar': promoDiscount,
      'delivery_fee_sar': 0.0,
      'total_sar': total,
    };
    final orderItems = orderedItems
        .map(
          (line) => <String, dynamic>{
            'id': '${orderId}_${line.item.id}',
            'order_id': orderId,
            'menu_item_id': line.item.id,
            'item_name_snapshot': line.item.localizedName(false),
            'quantity': line.quantity,
            'unit_price_sar': line.unitPrice,
            'line_total_sar': line.total,
            'selected_options': line.selectedOptions
                .map((option) => line.item.optionLabel(option, false))
                .join(', '),
            'instructions': line.specialInstructions.trim(),
          },
        )
        .toList();

    if (const {
      'Visa / Mastercard',
      'Apple Pay',
      'Google Pay',
    }.contains(_paymentMethod)) {
      FocusScope.of(context).unfocus();
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentScreen(order: order, items: orderItems),
        ),
      );
      return;
    }

    try {
      await completeLocalDemoOrder(context, order: order, items: orderItems);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.text(
              'Unable to save the demo order. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final CartProvider cart = context.watch<CartProvider>();
    final LoyaltyProvider loyalty = context.watch<LoyaltyProvider>();
    final branches = context.watch<BranchProvider>().branches;
    final selectedBranch = branches.isEmpty
        ? null
        : branches.firstWhere(
            (candidate) => candidate.id == _selectedBranchId,
            orElse: () => branches.first,
          );
    final double rewardDiscount = loyalty.discountForSubtotal(cart.total);
    final double promoDiscount = _promoDiscountFor(cart.total, rewardDiscount);
    final double discount = rewardDiscount + promoDiscount;
    final double finalTotal = cart.total - discount;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Checkout'))),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Card(
                  color: AppColors.secondary.withValues(alpha: 0.08),
                  child: ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text(context.l10n.text('Demo checkout')),
                    subtitle: Text(
                      context.l10n.text(
                        'Demo preview only. Orders are not sent and payments are not taken.',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  color: AppColors.primary.withValues(alpha: 0.09),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              color: AppColors.primary,
                              size: 30,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '✨ You have ${loyalty.points} Loyalty Points available to redeem',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: AppColors.secondary,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Sample balance; no customer account is connected.',
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed:
                              loyalty.hasRedeemedReward ||
                                  loyalty.points <
                                      LoyaltyProvider.pointsPerReward
                              ? null
                              : () => loyalty.redeemPoints(),
                          icon: const Icon(Icons.redeem_rounded),
                          label: Text(
                            loyalty.hasRedeemedReward
                                ? '100 points redeemed'
                                : 'Redeem 100 points for SAR 10 off',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle(title: context.l10n.text('Delivery or Pickup')),
                const SizedBox(height: 10),
                _ChoiceCard(
                  title: context.l10n.text('Delivery'),
                  subtitle: context.l10n.text(
                    'Bring your order to your location',
                  ),
                  icon: Icons.delivery_dining_rounded,
                  selected: _deliveryMethod == 'Delivery',
                  onTap: () => setState(() => _deliveryMethod = 'Delivery'),
                ),
                _ChoiceCard(
                  title: context.l10n.text('Personal Pickup'),
                  subtitle: context.l10n.text(
                    'Collect your order from the restaurant',
                  ),
                  icon: Icons.storefront_rounded,
                  selected: _deliveryMethod == 'Personal Pickup',
                  onTap: () =>
                      setState(() => _deliveryMethod = 'Personal Pickup'),
                ),
                _ChoiceCard(
                  title: context.l10n.text('Car Pickup'),
                  subtitle: context.l10n.text(
                    'We will bring it to your parked car',
                  ),
                  icon: Icons.directions_car_rounded,
                  selected: _deliveryMethod == 'Car Pickup',
                  onTap: () => setState(() => _deliveryMethod = 'Car Pickup'),
                ),
                if (_deliveryMethod == 'Car Pickup') ...[
                  const SizedBox(height: 8),
                  _CarDetailsFields(
                    carTypeController: _carTypeController,
                    carColorController: _carColorController,
                    licensePlateController: _licensePlateController,
                    validator: (value) => _required(context, value),
                  ),
                ],
                const SizedBox(height: 20),
                _SectionTitle(title: context.l10n.text('Contact details')),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customerNameController,
                  autofillHints: const [],
                  textCapitalization: TextCapitalization.words,
                  validator: (value) => _required(context, value),
                  decoration: InputDecoration(
                    labelText: context.l10n.text('Full name'),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _customerPhoneController,
                  autofillHints: const [],
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  validator: (value) => _required(context, value),
                  decoration: InputDecoration(
                    labelText: context.l10n.text('Contact phone'),
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                ),
                if (_deliveryMethod == 'Delivery') ...[
                  const SizedBox(height: 20),
                  _SectionTitle(title: context.l10n.text('Delivery address')),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _deliveryAddressController,
                    autofillHints: const [],
                    textCapitalization: TextCapitalization.sentences,
                    validator: (value) => _required(context, value),
                    decoration: InputDecoration(
                      labelText: context.l10n.text('Street and building'),
                      prefixIcon: const Icon(Icons.home_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _deliveryAreaController,
                    autofillHints: const [],
                    textCapitalization: TextCapitalization.words,
                    validator: (value) => _required(context, value),
                    decoration: InputDecoration(
                      labelText: context.l10n.text('District / area'),
                      prefixIcon: const Icon(Icons.location_on_outlined),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _SectionTitle(title: context.l10n.text('Restaurant branch')),
                const SizedBox(height: 10),
                if (selectedBranch == null)
                  Text(
                    context.l10n.isArabic
                        ? 'لا توجد فروع نشطة.'
                        : 'There are no active branches.',
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedBranch.id,
                    decoration: InputDecoration(
                      labelText: context.l10n.text('Choose a branch'),
                      prefixIcon: const Icon(Icons.storefront_outlined),
                    ),
                    items: branches
                        .map(
                          (branch) => DropdownMenuItem<String>(
                            value: branch.id,
                            child: Text(
                              context.l10n.text(
                                branch.localizedName(context.l10n.isArabic),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id != null) setState(() => _selectedBranchId = id);
                    },
                  ),
                  const SizedBox(height: 8),
                  _BranchContactPreview(branch: selectedBranch),
                ],
                const SizedBox(height: 24),
                _SectionTitle(title: context.l10n.text('Payment Method')),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'Cash on Delivery',
                  groupValue: _paymentMethod,
                  title: Text(context.l10n.text('Cash on Delivery')),
                  onChanged: (value) {
                    if (value != null) setState(() => _paymentMethod = value);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.text('Online payment demo'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _OnlinePaymentButton(
                      label: 'Visa / Mastercard',
                      icon: Icons.credit_card_rounded,
                      selected: _paymentMethod == 'Visa / Mastercard',
                      onPressed: () =>
                          setState(() => _paymentMethod = 'Visa / Mastercard'),
                    ),
                    _OnlinePaymentButton(
                      label: 'Apple Pay',
                      icon: Icons.phone_iphone_rounded,
                      selected: _paymentMethod == 'Apple Pay',
                      onPressed: () =>
                          setState(() => _paymentMethod = 'Apple Pay'),
                    ),
                    _OnlinePaymentButton(
                      label: 'Google Pay',
                      icon: Icons.account_balance_wallet_outlined,
                      selected: _paymentMethod == 'Google Pay',
                      onPressed: () =>
                          setState(() => _paymentMethod = 'Google Pay'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.text('Demo only. No real payment is processed.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.text('Promo Code / Coupon'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _promoCodeController,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.left,
                                textCapitalization:
                                    TextCapitalization.characters,
                                onChanged: (_) {
                                  if (_appliedPromoCode != null ||
                                      _promoStatusMessage != null) {
                                    setState(() {
                                      _appliedPromoCode = null;
                                      _promoStatusMessage = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  hintText: context.l10n.text('Enter code'),
                                  prefixIcon: Icon(Icons.local_offer_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              onPressed: _applyPromoCode,
                              child: Text(context.l10n.text('Apply')),
                            ),
                          ],
                        ),
                        if (_promoStatusMessage != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _promoStatusMessage!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: _appliedPromoCode == null
                                      ? Theme.of(context).colorScheme.error
                                      : AppColors.success,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          context.l10n.text(
                            'Use DEMO10 for SAR 10 off (demo only).',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _SummaryLine(
                  label: context.l10n.text('Subtotal'),
                  amount: cart.total,
                ),
                if (rewardDiscount > 0)
                  _SummaryLine(
                    label: context.l10n.text(
                      loyalty.redeemedReward ?? 'Loyalty discount',
                    ),
                    amount: -rewardDiscount,
                    valueColor: AppColors.success,
                  ),
                if (promoDiscount > 0)
                  _SummaryLine(
                    label: context.l10n.text('Promo code (DEMO10)'),
                    amount: -promoDiscount,
                    valueColor: AppColors.success,
                  ),
                const Divider(height: 28),
                _SummaryLine(
                  label: context.l10n.text('Total'),
                  amount: finalTotal,
                  isTotal: true,
                ),
                if (_deliveryMethod == 'Delivery') ...[
                  const SizedBox(height: 8),
                  Text(
                    context.l10n.text(
                      'Delivery fee is not configured; the total excludes it.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 16),
                _SectionTitle(title: context.l10n.text('Order summary')),
                const SizedBox(height: 8),
                ...cart.items.map(
                  (line) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${line.quantity} × ${context.l10n.text(line.item.localizedName(context.l10n.isArabic))}',
                              ),
                              if (line.selectedOptions.isNotEmpty)
                                Text(
                                  line.selectedOptions
                                      .map(
                                        (option) => context.l10n.text(
                                          line.item.optionLabel(
                                            option,
                                            context.l10n.isArabic,
                                          ),
                                        ),
                                      )
                                      .join(', '),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              if (line.specialInstructions.trim().isNotEmpty)
                                Text(
                                  '${context.l10n.text('Special instructions')}: ${line.specialInstructions.trim()}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          SaudiFormatters.formatSar(
                            line.total,
                            arabic: context.l10n.isArabic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: cart.items.isEmpty ? null : _placeOrder,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      'Place Order · ${SaudiFormatters.formatSar(finalTotal)}',
                    ),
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

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }
}

class _BranchContactPreview extends StatelessWidget {
  final RestaurantBranch branch;

  const _BranchContactPreview({required this.branch});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${context.l10n.text(branch.localizedAddress(context.l10n.isArabic))} · ${branch.phone}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: context.l10n.text('Directions'),
              onPressed: () => openExternalLink(context, branch.mapUri),
              icon: const Icon(Icons.directions_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: selected ? AppColors.primary.withValues(alpha: 0.1) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ListTile(
          leading: Icon(icon, color: selected ? AppColors.primary : null),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: Radio<bool>(
            value: true,
            groupValue: selected,
            onChanged: (_) => onTap(),
          ),
        ),
      ),
    );
  }
}

class _OnlinePaymentButton extends StatelessWidget {
  const _OnlinePaymentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: selected ? colors.primary : null,
        backgroundColor: selected
            ? colors.primary.withValues(alpha: 0.08)
            : null,
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
    );
  }
}

class _CarDetailsFields extends StatelessWidget {
  final TextEditingController carTypeController;
  final TextEditingController carColorController;
  final TextEditingController licensePlateController;
  final String? Function(String?) validator;

  const _CarDetailsFields({
    required this.carTypeController,
    required this.carColorController,
    required this.licensePlateController,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextFormField(
          controller: carTypeController,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('Car Type'),
            prefixIcon: Icon(Icons.directions_car_filled_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: carColorController,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('Car Color'),
            prefixIcon: Icon(Icons.palette_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: licensePlateController,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('License Plate'),
            prefixIcon: Icon(Icons.pin_outlined),
          ),
        ),
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final double amount;
  final bool isTotal;
  final Color? valueColor;

  const _SummaryLine({
    required this.label,
    required this.amount,
    this.isTotal = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isTotal
              ? Theme.of(context).textTheme.titleLarge
              : Theme.of(context).textTheme.bodyLarge,
        ),
        Text(
          SaudiFormatters.formatSarSigned(
            amount,
            arabic: context.l10n.isArabic,
          ),
          style:
              (isTotal
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.bodyLarge)
                  ?.copyWith(
                    color: valueColor ?? (isTotal ? AppColors.secondary : null),
                    fontWeight: isTotal ? FontWeight.w700 : null,
                  ),
        ),
      ],
    );
  }
}
