import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/restaurant_branch.dart';
import '../data/admin_repository.dart';
import '../data/supabase_config.dart';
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
  final FocusNode _customerNameFocusNode = FocusNode();
  final FocusNode _customerPhoneFocusNode = FocusNode();
  final FocusNode _deliveryAddressFocusNode = FocusNode();
  final FocusNode _deliveryAreaFocusNode = FocusNode();
  final FocusNode _carTypeFocusNode = FocusNode();
  final FocusNode _carColorFocusNode = FocusNode();
  final FocusNode _licensePlateFocusNode = FocusNode();

  static const String _demoPromoCode = 'DEMO10';
  String? _appliedPromoCode;
  String? _promoStatusMessage;

  String _deliveryMethod = 'Delivery';
  String _selectedBranchId = restaurantBranches.first.id;
  String _paymentMethod = 'Cash';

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
    _customerNameFocusNode.dispose();
    _customerPhoneFocusNode.dispose();
    _deliveryAddressFocusNode.dispose();
    _deliveryAreaFocusNode.dispose();
    _carTypeFocusNode.dispose();
    _carColorFocusNode.dispose();
    _licensePlateFocusNode.dispose();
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
    setState(() {
      if (code == _demoPromoCode) {
        _appliedPromoCode = _demoPromoCode;
        _promoStatusMessage = context.l10n.text(
          'DEMO10 applied: SAR 10 off this demo order.',
        );
      } else {
        _appliedPromoCode = null;
        _promoStatusMessage = context.l10n.text(
          code.isEmpty
              ? 'Enter a promo code first.'
              : 'Invalid demo code. Try DEMO10.',
        );
      }
    });
  }

  double _promoDiscountFor(double subtotal, double rewardDiscount) {
    if (_appliedPromoCode != _demoPromoCode) return 0;
    final remaining = subtotal - rewardDiscount;
    return remaining < 10 ? remaining : 10;
  }

  Future<void> _placeOrder() async {
    final formIsValid = _formKey.currentState?.validate() ?? false;
    if (!formIsValid) {
      await _focusFirstInvalidRequiredField();
      return;
    }

    final CartProvider cart = context.read<CartProvider>();
    final LoyaltyProvider loyalty = context.read<LoyaltyProvider>();
    final branches = context.read<BranchProvider>().branches;
    if (branches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.text('No active branches are available.')),
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    final branch = branches.firstWhere(
      (candidate) => candidate.id == _selectedBranchId,
      orElse: () => branches.first,
    );
    final orderedItems = List<CartItem>.of(cart.items);
    final orderNotes = cart.orderNotes.trim();
    final subtotal = cart.total;
    final rewardDiscount = loyalty.discountForSubtotal(subtotal);
    final promoDiscount = _promoDiscountFor(subtotal, rewardDiscount);
    final discount = rewardDiscount + promoDiscount;
    final total = subtotal - discount;
    final createdAt = DateTime.now();
    final orderId = 'demo_${createdAt.microsecondsSinceEpoch}';
    final reference = 'DEMO-${createdAt.millisecondsSinceEpoch}';
    final isLocalDemo = SupabaseConfig.client == null;
    final deliveryAddress = _deliveryMethod == 'Delivery'
        ? _deliveryAddressController.text.trim()
        : null;
    final deliveryArea = _deliveryMethod == 'Delivery'
        ? _deliveryAreaController.text.trim()
        : null;
    final deliveryDetails = <String, dynamic>{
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
    };

    final demoOrder = <String, dynamic>{
      'id': orderId,
      'order_number': reference,
      'status': 'pending',
      'fulfillment_type': _deliveryMethod,
      'customer_name': _customerNameController.text.trim(),
      'customer_phone': _customerPhoneController.text.trim(),
      'delivery_address': deliveryAddress == null
          ? null
          : '$deliveryAddress, $deliveryArea',
      'delivery_details': deliveryDetails,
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
    final demoOrderItems = orderedItems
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

    const onlineDemoMethods = {
      'Mada',
      'Visa / Mastercard',
      'Apple Pay',
      'Google Pay',
    };
    if (isLocalDemo && onlineDemoMethods.contains(_paymentMethod)) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              PaymentScreen(order: demoOrder, items: demoOrderItems),
        ),
      );
      return;
    }

    if (isLocalDemo) {
      await AdminRepository.demo().saveDemoOrder(
        order: demoOrder,
        items: demoOrderItems,
      );
    }
    if (!mounted) return;

    // This deliberately remains a local-only demo. It does not log customer
    // details, contact a restaurant, or process a payment.
    cart.clear();
    loyalty.clearRedeemedReward();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.check_circle_rounded,
          color: AppColors.success,
          size: 52,
        ),
        title: Text(dialogContext.l10n.text('Demo order saved')),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.6,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLocalDemo) ...[
                  Text(
                    dialogContext.l10n.text(
                      'This order is saved in this session and appears in Admin > Orders.',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  dialogContext.l10n.text(
                    'Demo only: this order was not sent to the restaurant and no payment was taken.',
                  ),
                ),
                const SizedBox(height: 12),
                _ReviewValue(
                  label: dialogContext.l10n.text('Demo reference'),
                  value: reference,
                  valueDirection: TextDirection.ltr,
                  singleLine: true,
                ),
                _ReviewValue(
                  label: dialogContext.l10n.text('Restaurant branch'),
                  value: dialogContext.l10n.text(
                    branch.localizedName(dialogContext.l10n.isArabic),
                  ),
                  singleLine: true,
                ),
                _ReviewValue(
                  label: dialogContext.l10n.text('Order type'),
                  value: dialogContext.l10n.text(_deliveryMethod),
                ),
                _ReviewValue(
                  label: dialogContext.l10n.text('Full name'),
                  value: _customerNameController.text.trim(),
                ),
                _ReviewValue(
                  label: dialogContext.l10n.text('Contact phone'),
                  value: _customerPhoneController.text.trim(),
                  valueDirection: TextDirection.ltr,
                  singleLine: true,
                ),
                if (_deliveryMethod == 'Delivery')
                  _ReviewValue(
                    label: dialogContext.l10n.text('Delivery address'),
                    value:
                        '${_deliveryAddressController.text.trim()}, ${_deliveryAreaController.text.trim()}',
                  ),
                if (_deliveryMethod == 'Delivery')
                  _ReviewValue(
                    label: dialogContext.l10n.text('Delivery fee'),
                    value: dialogContext.l10n.text(
                      'No delivery fee is calculated for this demo.',
                    ),
                  ),
                _ReviewValue(
                  label: dialogContext.l10n.text('Payment at handoff'),
                  value: dialogContext.l10n.text(_paymentMethod),
                ),
                const Divider(height: 20),
                ...orderedItems.map(
                  (line) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${line.quantity} × ${dialogContext.l10n.text(line.item.localizedName(dialogContext.l10n.isArabic))}',
                                style: Theme.of(
                                  dialogContext,
                                ).textTheme.titleSmall,
                              ),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                SaudiFormatters.formatSar(
                                  line.total,
                                  arabic: dialogContext.l10n.isArabic,
                                  arabicNumerals: dialogContext.l10n.isArabic,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (line.selectedOptions.isNotEmpty)
                          Text(
                            line.selectedOptions
                                .map(
                                  (option) => dialogContext.l10n.text(
                                    line.item.optionLabel(
                                      option,
                                      dialogContext.l10n.isArabic,
                                    ),
                                  ),
                                )
                                .join(', '),
                          ),
                        if (line.specialInstructions.trim().isNotEmpty)
                          Text(
                            '${dialogContext.l10n.text('Special instructions')}: ${line.specialInstructions.trim()}',
                          ),
                      ],
                    ),
                  ),
                ),
                if (orderNotes.isNotEmpty)
                  _ReviewValue(
                    label: dialogContext.l10n.text('Order note'),
                    value: orderNotes,
                  ),
                const Divider(height: 20),
                _ReviewValue(
                  label: dialogContext.l10n.text('Total'),
                  value: SaudiFormatters.formatSar(
                    total,
                    arabic: dialogContext.l10n.isArabic,
                    arabicNumerals: dialogContext.l10n.isArabic,
                  ),
                  isEmphasized: true,
                  valueDirection: TextDirection.ltr,
                  singleLine: true,
                ),
              ],
            ),
          ),
        ),
        actions: [
          Center(
            child: FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.l10n.text('Back to Home')),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _focusFirstInvalidRequiredField() async {
    final requiredFields = <(TextEditingController, FocusNode)>[
      if (_deliveryMethod == 'Car Pickup')
        (_carTypeController, _carTypeFocusNode),
      if (_deliveryMethod == 'Car Pickup')
        (_carColorController, _carColorFocusNode),
      if (_deliveryMethod == 'Car Pickup')
        (_licensePlateController, _licensePlateFocusNode),
      (_customerNameController, _customerNameFocusNode),
      (_customerPhoneController, _customerPhoneFocusNode),
      if (_deliveryMethod == 'Delivery')
        (_deliveryAddressController, _deliveryAddressFocusNode),
      if (_deliveryMethod == 'Delivery')
        (_deliveryAreaController, _deliveryAreaFocusNode),
    ];

    for (final (controller, focusNode) in requiredFields) {
      if (controller.text.trim().isNotEmpty) continue;
      final fieldContext = focusNode.context;
      if (fieldContext != null) {
        await Scrollable.ensureVisible(
          fieldContext,
          alignment: 0.25,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      focusNode.requestFocus();
      return;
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final OutlineInputBorder inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: AppColors.subtle.withValues(alpha: 0.42)),
    );
    final InputDecorationTheme inputTheme = InputDecorationTheme(
      filled: true,
      fillColor: AppColors.cardSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colorScheme.error, width: 1.5),
      ),
    );

    return Theme(
      data: Theme.of(context).copyWith(inputDecorationTheme: inputTheme),
      child: Scaffold(
        appBar: AppBar(title: Text(context.l10n.text('Checkout'))),
        body: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  20,
                  8,
                  20,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    _LoyaltyVoucherCard(
                      points: loyalty.points,
                      hasRedeemedReward: loyalty.hasRedeemedReward,
                      onRedeem: loyalty.redeemPoints,
                    ),
                    const SizedBox(height: 20),
                    _SectionTitle(
                      title: context.l10n.text('Delivery or Pickup'),
                    ),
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
                      onTap: () =>
                          setState(() => _deliveryMethod = 'Car Pickup'),
                    ),
                    if (_deliveryMethod == 'Car Pickup') ...[
                      const SizedBox(height: 8),
                      _CarDetailsFields(
                        carTypeController: _carTypeController,
                        carColorController: _carColorController,
                        licensePlateController: _licensePlateController,
                        validator: (value) => _required(context, value),
                        carTypeFocusNode: _carTypeFocusNode,
                        carColorFocusNode: _carColorFocusNode,
                        licensePlateFocusNode: _licensePlateFocusNode,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionTitle(title: context.l10n.text('Contact details')),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _customerNameController,
                      focusNode: _customerNameFocusNode,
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
                      focusNode: _customerPhoneFocusNode,
                      autofillHints: const [],
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      validator: (value) => _required(context, value),
                      decoration: InputDecoration(
                        labelText: context.l10n.text('Contact phone'),
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                    ),
                    if (_deliveryMethod == 'Delivery') ...[
                      const SizedBox(height: 20),
                      _SectionTitle(
                        title: context.l10n.text('Delivery address'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _deliveryAddressController,
                        focusNode: _deliveryAddressFocusNode,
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
                        focusNode: _deliveryAreaFocusNode,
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
                    _SectionTitle(
                      title: context.l10n.text('Restaurant branch'),
                    ),
                    const SizedBox(height: 10),
                    if (selectedBranch == null)
                      Text(
                        context.l10n.isArabic
                            ? 'لا توجد فروع نشطة.'
                            : 'There are no active branches.',
                      )
                    else ...[
                      DropdownButtonFormField<String>(
                        isExpanded: true,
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (id) {
                          if (id != null) {
                            setState(() => _selectedBranchId = id);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      _BranchContactPreview(branch: selectedBranch),
                    ],
                    const SizedBox(height: 24),
                    _SectionTitle(
                      title: context.l10n.text('Payment at handoff'),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _PaymentChip(
                          label: context.l10n.text('Cash'),
                          icon: Icons.payments_rounded,
                          selected: _paymentMethod == 'Cash',
                          onSelected: () =>
                              setState(() => _paymentMethod = 'Cash'),
                        ),
                        _PaymentChip(
                          label: context.l10n.text('Card at handoff'),
                          icon: Icons.credit_card_rounded,
                          selected: _paymentMethod == 'Card at handoff',
                          onSelected: () => setState(
                            () => _paymentMethod = 'Card at handoff',
                          ),
                        ),
                      ],
                    ),
                    if (SupabaseConfig.client == null) ...[
                      const SizedBox(height: 18),
                      _SectionTitle(
                        title: context.l10n.text('Online payment demo'),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _PaymentChip(
                            label: context.l10n.text('Mada card'),
                            icon: Icons.credit_card_rounded,
                            selected: _paymentMethod == 'Mada',
                            onSelected: () =>
                                setState(() => _paymentMethod = 'Mada'),
                          ),
                          _PaymentChip(
                            label: context.l10n.text('Cards'),
                            icon: Icons.credit_card_rounded,
                            selected: _paymentMethod == 'Visa / Mastercard',
                            onSelected: () => setState(
                              () => _paymentMethod = 'Visa / Mastercard',
                            ),
                          ),
                          _PaymentChip(
                            label: 'Apple Pay',
                            icon: Icons.phone_iphone_rounded,
                            selected: _paymentMethod == 'Apple Pay',
                            onSelected: () =>
                                setState(() => _paymentMethod = 'Apple Pay'),
                          ),
                          _PaymentChip(
                            label: 'Google Pay',
                            icon: Icons.account_balance_wallet_outlined,
                            selected: _paymentMethod == 'Google Pay',
                            onSelected: () =>
                                setState(() => _paymentMethod = 'Google Pay'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.text(
                        'Card at handoff collects no card details. Online payment options are demos only; no real payment is processed. Do not enter real card details.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.local_offer_outlined),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.l10n.text('Promo Code / Coupon'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _promoCodeController,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    onChanged: (value) {
                                      if (_appliedPromoCode != null &&
                                          value.trim().toUpperCase() !=
                                              _appliedPromoCode) {
                                        setState(() {
                                          _appliedPromoCode = null;
                                          _promoStatusMessage = null;
                                        });
                                      }
                                    },
                                    decoration: InputDecoration(
                                      hintText: context.l10n.text('Enter code'),
                                      prefixIcon: const Icon(
                                        Icons.confirmation_number_outlined,
                                      ),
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
                            const SizedBox(height: 8),
                            if (_promoStatusMessage != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  _promoStatusMessage!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: _appliedPromoCode != null
                                            ? AppColors.success
                                            : Theme.of(
                                                context,
                                              ).colorScheme.error,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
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
                    if (_deliveryMethod == 'Delivery') ...[
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.text(
                          'Delivery charges are not included in this demo total.',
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
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  if (line.specialInstructions
                                      .trim()
                                      .isNotEmpty)
                                    Text(
                                      '${context.l10n.text('Special instructions')}: ${line.specialInstructions.trim()}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                SaudiFormatters.formatSar(
                                  line.total,
                                  arabic: context.l10n.isArabic,
                                  arabicNumerals: context.l10n.isArabic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _CheckoutBottomBar(
          total: finalTotal,
          enabled: cart.items.isNotEmpty,
          paymentMethod: _paymentMethod,
          onPressed: _placeOrder,
        ),
      ),
    );
  }
}

class _CheckoutBottomBar extends StatelessWidget {
  const _CheckoutBottomBar({
    required this.total,
    required this.enabled,
    required this.paymentMethod,
    required this.onPressed,
  });

  final double total;
  final bool enabled;
  final String paymentMethod;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const onlineMethods = {
      'Mada',
      'Visa / Mastercard',
      'Apple Pay',
      'Google Pay',
    };
    final String actionLabel = context.l10n.text(
      onlineMethods.contains(paymentMethod)
          ? 'Continue to payment'
          : 'Place Order',
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.subtle.withValues(alpha: 0.2)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(alpha: 0.1),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Align(
          alignment: Alignment.center,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.text('Total'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              SaudiFormatters.formatSar(
                                total,
                                arabic: context.l10n.isArabic,
                                arabicNumerals: context.l10n.isArabic,
                              ),
                              maxLines: 1,
                              softWrap: false,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: AppColors.secondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: enabled ? onPressed : null,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            actionLabel,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                      ),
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

class _LoyaltyVoucherCard extends StatelessWidget {
  const _LoyaltyVoucherCard({
    required this.points,
    required this.hasRedeemedReward,
    required this.onRedeem,
  });

  final int points;
  final bool hasRedeemedReward;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    const int pointsPerReward = LoyaltyProvider.pointsPerReward;
    final int pointsToNextReward = pointsPerReward - points % pointsPerReward;
    final double progress = (points % pointsPerReward) / pointsPerReward;
    final bool canRedeem = !hasRedeemedReward && points >= pointsPerReward;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AppColors.secondary, AppColors.primary],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.stars_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.l10n.loyaltyPointsAvailable(points),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Text(
                    context.l10n.text('DEMO'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.text(
                'Sample balance; no customer account is connected.',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
            const SizedBox(height: 14),
            Divider(color: Colors.white.withValues(alpha: 0.24), height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.text('Loyalty Points'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        '$points ${context.l10n.text('points')}',
                        maxLines: 1,
                        softWrap: false,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: context.l10n.pointsUntilReward(pointsToNextReward),
              value: '${(progress * 100).round()}%',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.24),
                  color: AppColors.subtle,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.pointsUntilReward(pointsToNextReward),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.84),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canRedeem ? onRedeem : null,
                icon: Icon(
                  hasRedeemedReward
                      ? Icons.check_circle_outline_rounded
                      : Icons.redeem_rounded,
                ),
                label: Text(
                  context.l10n.text(
                    hasRedeemedReward
                        ? '100 points redeemed'
                        : 'Redeem 100 points for SAR 10 off',
                  ),
                  textAlign: TextAlign.center,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.secondary,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.58),
                  disabledForegroundColor: AppColors.secondary.withValues(
                    alpha: 0.62,
                  ),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ],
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

class _ReviewValue extends StatelessWidget {
  final String label;
  final String value;
  final bool isEmphasized;
  final TextDirection? valueDirection;
  final bool singleLine;

  const _ReviewValue({
    required this.label,
    required this.value,
    this.isEmphasized = false,
    this.valueDirection,
    this.singleLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: isEmphasized
          ? Row(
              children: [
                Expanded(child: Text(label)),
                const SizedBox(width: 12),
                Flexible(
                  child: Directionality(
                    textDirection: valueDirection ?? Directionality.of(context),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        maxLines: singleLine ? 1 : null,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  width: double.infinity,
                  child: Directionality(
                    textDirection: valueDirection ?? Directionality.of(context),
                    child: Text(
                      value,
                      maxLines: singleLine ? 1 : null,
                      overflow: singleLine
                          ? TextOverflow.ellipsis
                          : TextOverflow.clip,
                    ),
                  ),
                ),
              ],
            ),
    );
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.text(
                      branch.localizedAddress(context.l10n.isArabic),
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      branch.phone,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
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
    final BorderRadius borderRadius = BorderRadius.circular(16);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.07)
            : AppColors.cardSurface,
        borderRadius: borderRadius,
        border: Border.all(
          color: selected
              ? AppColors.primary
              : AppColors.subtle.withValues(alpha: 0.22),
          width: selected ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(
              alpha: selected ? 0.1 : 0.035,
            ),
            blurRadius: selected ? 14 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: selected ? 0.12 : 0.07,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: selected ? AppColors.primary : AppColors.secondary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Radio<bool>(
                  value: true,
                  groupValue: selected,
                  onChanged: (_) => onTap(),
                ),
              ],
            ),
          ),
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
  final FocusNode carTypeFocusNode;
  final FocusNode carColorFocusNode;
  final FocusNode licensePlateFocusNode;

  const _CarDetailsFields({
    required this.carTypeController,
    required this.carColorController,
    required this.licensePlateController,
    required this.validator,
    required this.carTypeFocusNode,
    required this.carColorFocusNode,
    required this.licensePlateFocusNode,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextFormField(
          controller: carTypeController,
          focusNode: carTypeFocusNode,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('Car Type'),
            prefixIcon: Icon(Icons.directions_car_filled_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: carColorController,
          focusNode: carColorFocusNode,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('Car Color'),
            prefixIcon: Icon(Icons.palette_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: licensePlateController,
          focusNode: licensePlateFocusNode,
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

class _PaymentChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  const _PaymentChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.cardSurface,
          borderRadius: borderRadius,
          border: Border.all(
            color: selected
                ? AppColors.primary
                : AppColors.subtle.withValues(alpha: 0.24),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(
                alpha: selected ? 0.09 : 0.03,
              ),
              blurRadius: selected ? 12 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onSelected,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? Icons.check_circle_rounded : icon,
                    size: 20,
                    color: selected ? AppColors.primary : AppColors.secondary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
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

class _SummaryLine extends StatelessWidget {
  final String label;
  final double amount;
  final Color? valueColor;

  const _SummaryLine({
    required this.label,
    required this.amount,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                SaudiFormatters.formatSarSigned(
                  amount,
                  arabic: context.l10n.isArabic,
                  arabicNumerals: context.l10n.isArabic,
                ),
                maxLines: 1,
                softWrap: false,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: valueColor),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
