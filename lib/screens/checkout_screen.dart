import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/restaurant_branch.dart';
import '../data/order_service.dart';
import '../data/supabase_config.dart';
import '../providers/cart_provider.dart';
import '../providers/branch_provider.dart';
import '../providers/loyalty_provider.dart';
import '../providers/restaurant_info_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/external_links.dart';
import '../utils/form_validators.dart';
import '../utils/saudi_formatters.dart';
import '../utils/vat.dart';
import '../widgets/contact_social_section.dart';
import '../widgets/section_header.dart';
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
  String _paymentMethod = 'Cash';
  bool _submitted = false;
  bool _isSubmitting = false;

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

  /// True when orders go to the restaurant through Supabase.
  bool get _isLive => SupabaseConfig.orderService != null;

  /// Promo codes stay demo-only: customers cannot check a real code before
  /// ordering yet.
  double _rewardDiscountFor(LoyaltyProvider loyalty, CartProvider cart) =>
      loyalty.discountForSubtotal(
        cart.total,
        freeMealValue: _mostExpensiveDish(cart),
      );

  /// Price of the most expensive dish in the cart, with its options. The
  /// meal card makes this dish free, the same way the database works it out.
  static double _mostExpensiveDish(CartProvider cart) => cart.items.fold(
    0,
    (highest, line) => line.unitPrice > highest ? line.unitPrice : highest,
  );

  @override
  void initState() {
    super.initState();
    // Show the latest points (staff may have completed an order). Does
    // nothing in demo mode.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LoyaltyProvider>().refresh();
    });
  }

  double _promoDiscountFor(double subtotal, double rewardDiscount) {
    if (_isLive || _appliedPromoCode != _demoPromoCode) return 0;
    final remaining = subtotal - rewardDiscount;
    return remaining < 10 ? remaining : 10;
  }

  Future<void> _placeOrder() async {
    if (_isSubmitting) return;
    setState(() => _submitted = true);
    final FormState? form = _formKey.currentState;
    final Set<FormFieldState<Object?>> invalidFields =
        form?.validateGranularly() ?? const {};
    if (invalidFields.isNotEmpty) {
      HapticFeedback.heavyImpact();
      final BuildContext firstInvalid = invalidFields.first.context;
      Scrollable.ensureVisible(
        firstInvalid,
        duration: const Duration(milliseconds: 300),
        alignment: 0.2,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.text('Please check the highlighted fields.'),
            ),
          ),
        );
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
    final rewardDiscount = _rewardDiscountFor(loyalty, cart);
    final promoDiscount = _promoDiscountFor(subtotal, rewardDiscount);
    final discount = rewardDiscount + promoDiscount;
    final total = subtotal - discount;
    final createdAt = DateTime.now();
    final orderId = 'demo_${createdAt.microsecondsSinceEpoch}';
    final reference = 'DEMO-${createdAt.millisecondsSinceEpoch}';
    final OrderService? orderService = SupabaseConfig.orderService;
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
      'customer_phone': FormValidators.normalizePhone(
        _customerPhoneController.text,
      ),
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
      'vat_rate_percent': VatBreakdown.saudiVatRatePercent,
      'vat_sar': VatBreakdown.fromInclusiveTotal(total).vat,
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

    if (orderService != null) {
      await _submitLiveOrder(
        orderService,
        params: buildPlaceOrderParams(
          branchId: branch.id,
          fulfillmentType: _deliveryMethod,
          customerName: demoOrder['customer_name'] as String,
          customerPhone: demoOrder['customer_phone'] as String,
          items: orderedItems,
          paymentMethod: _paymentMethod,
          deliveryAddress: demoOrder['delivery_address'] as String?,
          deliveryDetails: deliveryDetails,
          orderNotes: orderNotes,
          rewardCode: loyalty.rewardCode,
        ),
        confirmation: demoOrder,
        confirmationItems: demoOrderItems,
      );
      return;
    }

    const onlineDemoMethods = {
      'Mada',
      'Visa / Mastercard',
      'Apple Pay',
      'Google Pay',
    };
    if (onlineDemoMethods.contains(_paymentMethod)) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              PaymentScreen(order: demoOrder, items: demoOrderItems),
        ),
      );
      return;
    }

    // Demo mode: the order stays on this phone. It does not contact the
    // restaurant or process a payment.
    setState(() => _isSubmitting = true);
    try {
      await completeLocalDemoOrder(
        context,
        order: demoOrder,
        items: demoOrderItems,
      );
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
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Sends the order to the restaurant and shows the confirmation with the
  /// order number and total the database returned. On failure the cart is
  /// kept so the customer can try again.
  Future<void> _submitLiveOrder(
    OrderService orderService, {
    required Map<String, dynamic> params,
    required Map<String, dynamic> confirmation,
    required List<Map<String, dynamic>> confirmationItems,
  }) async {
    final CartProvider cart = context.read<CartProvider>();
    final LoyaltyProvider loyalty = context.read<LoyaltyProvider>();
    setState(() => _isSubmitting = true);
    try {
      final PlacedOrder placed = await orderService.placeOrder(params);
      if (!mounted) return;
      cart.clear();
      loyalty.orderPlaced();
      await showDemoOrderSuccessDialog(
        context,
        order: {
          ...confirmation,
          'id': placed.id,
          'order_number': placed.orderNumber,
          'subtotal_sar': placed.subtotal,
          'discount_sar': placed.discount,
          'total_sar': placed.total,
          'vat_sar': VatBreakdown.fromInclusiveTotal(placed.total).vat,
        },
        items: confirmationItems,
        isDemo: false,
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      final String message = error is OrderSubmissionException
          ? error.message
          : connectionProblemMessage;
      // Points may have changed; this also drops a reward they no longer
      // cover.
      unawaited(loyalty.refresh());
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.text(message))));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    final bool isLive = _isLive;
    final CartProvider cart = context.watch<CartProvider>();
    final LoyaltyProvider loyalty = context.watch<LoyaltyProvider>();
    final branches = context.watch<BranchProvider>().branches;
    final selectedBranch = branches.isEmpty
        ? null
        : branches.firstWhere(
            (candidate) => candidate.id == _selectedBranchId,
            orElse: () => branches.first,
          );
    final double rewardDiscount = _rewardDiscountFor(loyalty, cart);
    final double promoDiscount = _promoDiscountFor(cart.total, rewardDiscount);
    final double discount = rewardDiscount + promoDiscount;
    final double finalTotal = cart.total - discount;
    final VatBreakdown vat = VatBreakdown.fromInclusiveTotal(finalTotal);
    final String vatNumber =
        context.watch<RestaurantInfoProvider?>()?.info.vatNumber ?? '';

    if (cart.items.isEmpty && !_isSubmitting) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.text('Checkout'))),
        body: Center(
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
              onAction: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          ),
        ),
      );
    }

    String? localized(String? key) => key == null ? null : l10n.text(key);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('Checkout'))),
      body: Form(
        key: _formKey,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.xxl + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DemoNotice(
                    text: l10n.text(
                      isLive
                          ? 'Your order is sent to the restaurant. Pay when you receive it; no payment is taken in the app.'
                          : 'Demo preview only. Orders are not sent and payments are not taken.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _SectionTitle(
                    title: l10n.text('Order summary'),
                    trailing: TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(l10n.text('Edit')),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _OrderItemsCard(items: cart.items),
                  const SizedBox(height: AppSpacing.section),
                  _SectionTitle(title: l10n.text('Delivery or Pickup')),
                  const SizedBox(height: AppSpacing.md),
                  _ChoiceCard(
                    title: l10n.text('Delivery'),
                    subtitle: l10n.text('Bring your order to your location'),
                    icon: Icons.delivery_dining_rounded,
                    selected: _deliveryMethod == 'Delivery',
                    onTap: () => setState(() => _deliveryMethod = 'Delivery'),
                  ),
                  _ChoiceCard(
                    title: l10n.text('Personal Pickup'),
                    subtitle: l10n.text(
                      'Collect your order from the restaurant',
                    ),
                    icon: Icons.storefront_rounded,
                    selected: _deliveryMethod == 'Personal Pickup',
                    onTap: () =>
                        setState(() => _deliveryMethod = 'Personal Pickup'),
                  ),
                  _ChoiceCard(
                    title: l10n.text('Car Pickup'),
                    subtitle: l10n.text('We will bring it to your parked car'),
                    icon: Icons.directions_car_rounded,
                    selected: _deliveryMethod == 'Car Pickup',
                    onTap: () => setState(() => _deliveryMethod = 'Car Pickup'),
                  ),
                  if (_deliveryMethod == 'Car Pickup') ...[
                    const SizedBox(height: AppSpacing.sm),
                    _CarDetailsFields(
                      carTypeController: _carTypeController,
                      carColorController: _carColorController,
                      licensePlateController: _licensePlateController,
                      validator: (value) =>
                          localized(FormValidators.required(value)),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.section),
                  _SectionTitle(title: l10n.text('Contact details')),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _customerNameController,
                    autofillHints: const [],
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (value) => localized(FormValidators.name(value)),
                    decoration: InputDecoration(
                      labelText: l10n.text('Full name'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _customerPhoneController,
                    autofillHints: const [],
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    textDirection: TextDirection.ltr,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9٠-٩+\s\-]'),
                      ),
                      LengthLimitingTextInputFormatter(16),
                    ],
                    validator: (value) =>
                        localized(FormValidators.saudiMobile(value)),
                    decoration: InputDecoration(
                      labelText: l10n.text('Contact phone'),
                      hintText: '05XXXXXXXX',
                      hintTextDirection: TextDirection.ltr,
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                  ),
                  if (_deliveryMethod == 'Delivery') ...[
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle(title: l10n.text('Delivery address')),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _deliveryAddressController,
                      autofillHints: const [],
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      validator: (value) =>
                          localized(FormValidators.required(value)),
                      decoration: InputDecoration(
                        labelText: l10n.text('Street and building'),
                        prefixIcon: const Icon(Icons.home_outlined),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _deliveryAreaController,
                      autofillHints: const [],
                      textCapitalization: TextCapitalization.words,
                      validator: (value) =>
                          localized(FormValidators.required(value)),
                      decoration: InputDecoration(
                        labelText: l10n.text('District / area'),
                        prefixIcon: const Icon(Icons.location_on_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.section),
                  _SectionTitle(title: l10n.text('Restaurant branch')),
                  const SizedBox(height: AppSpacing.md),
                  if (selectedBranch == null)
                    Text(
                      arabic
                          ? 'لا توجد فروع نشطة.'
                          : 'There are no active branches.',
                    )
                  else ...[
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedBranch.id,
                      decoration: InputDecoration(
                        labelText: l10n.text('Choose a branch'),
                        prefixIcon: const Icon(Icons.storefront_outlined),
                      ),
                      items: branches
                          .map(
                            (branch) => DropdownMenuItem<String>(
                              value: branch.id,
                              child: Text(
                                l10n.text(branch.localizedName(arabic)),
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
                    const SizedBox(height: AppSpacing.sm),
                    _BranchContactPreview(branch: selectedBranch),
                  ],
                  const SizedBox(height: AppSpacing.section),
                  _SectionTitle(title: l10n.text('Payment Method')),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.text('Pay when you receive your order'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _PaymentChip(
                        label: l10n.text('Cash'),
                        icon: Icons.payments_rounded,
                        selected: _paymentMethod == 'Cash',
                        onSelected: () =>
                            setState(() => _paymentMethod = 'Cash'),
                      ),
                      _PaymentChip(
                        label: l10n.text('Card at handoff'),
                        icon: Icons.credit_card_rounded,
                        selected: _paymentMethod == 'Card at handoff',
                        onSelected: () =>
                            setState(() => _paymentMethod = 'Card at handoff'),
                      ),
                    ],
                  ),
                  if (!isLive) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.text('Online payment demo'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _PaymentChip(
                          label: l10n.text('Mada card'),
                          icon: Icons.credit_card_rounded,
                          selected: _paymentMethod == 'Mada',
                          onSelected: () =>
                              setState(() => _paymentMethod = 'Mada'),
                        ),
                        _PaymentChip(
                          label: l10n.text('Cards'),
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
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.text(
                      isLive
                          ? 'Card at handoff collects no card details.'
                          : 'Card at handoff collects no card details. Online payment options are demos only; no real payment is processed. Do not enter real card details.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.section),
                  _SectionTitle(
                    title: l10n.text(
                      isLive ? 'Your Rewards' : 'Rewards and promo code',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _LoyaltyVoucherCard(
                    points: loyalty.points,
                    hasRedeemedReward: loyalty.hasRedeemedReward,
                    redeemedReward: loyalty.redeemedReward,
                    onRedeem: loyalty.redeemPoints,
                    isLive: isLive,
                  ),
                  // Promo codes stay demo-only for now.
                  if (!isLive) ...[
                    const SizedBox(height: AppSpacing.md),
                    _PromoCodeField(
                      controller: _promoCodeController,
                      appliedCode: _appliedPromoCode,
                      statusMessage: _promoStatusMessage,
                      onApply: _applyPromoCode,
                      onChanged: (value) {
                        if (_appliedPromoCode != null &&
                            value.trim().toUpperCase() != _appliedPromoCode) {
                          setState(() {
                            _appliedPromoCode = null;
                            _promoStatusMessage = null;
                          });
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.section),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (discount > 0)
                          _SummaryLine(
                            label: l10n.text('Items'),
                            amount: cart.total,
                          ),
                        if (rewardDiscount > 0)
                          _SummaryLine(
                            label: l10n.text(
                              loyalty.redeemedReward ?? 'Loyalty discount',
                            ),
                            amount: -rewardDiscount,
                            valueColor: AppColors.success,
                          ),
                        if (promoDiscount > 0)
                          _SummaryLine(
                            label: l10n.text('Promo code (DEMO10)'),
                            amount: -promoDiscount,
                            valueColor: AppColors.success,
                          ),
                        _SummaryLine(
                          label: l10n.text('Subtotal excl. VAT'),
                          amount: vat.totalExclVat,
                        ),
                        _SummaryLine(
                          label: l10n.text('VAT 15%'),
                          amount: vat.vat,
                        ),
                        const Divider(height: AppSpacing.xxl),
                        _SummaryLine(
                          label: l10n.text('Total incl. VAT'),
                          amount: vat.totalInclVat,
                          emphasized: true,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.text('Prices include 15% VAT.'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (vatNumber.isNotEmpty)
                          VatNumberText(vatNumber: vatNumber),
                        if (_deliveryMethod == 'Delivery') ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.text(
                              'Delivery fee is not configured; the total excludes it.',
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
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
        enabled: cart.items.isNotEmpty && !_isSubmitting,
        paymentMethod: _paymentMethod,
        onPressed: _placeOrder,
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.text('Total'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Flexible(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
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
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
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
                  ],
                ),
              ),
            ),
          ],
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
    this.redeemedReward,
    this.isLive = false,
  });

  final int points;
  final bool hasRedeemedReward;

  /// The reward chosen for this order, e.g. "Free Pepsi" picked on Home.
  final String? redeemedReward;
  final VoidCallback onRedeem;
  final bool isLive;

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
                if (!isLive) ...[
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
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.text(
                isLive
                    ? 'Earn 1 point for every SAR 10 once your order is completed.'
                    : 'Sample balance; no customer account is connected.',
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
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$points ${context.l10n.text('points')}',
                          maxLines: 1,
                          softWrap: false,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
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
                    !hasRedeemedReward
                        ? 'Redeem 100 points for SAR 10 off'
                        : (redeemedReward == null ||
                              redeemedReward == '100 Points Redeemed')
                        ? '100 points redeemed'
                        : redeemedReward!,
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
  final Widget? trailing;

  const _SectionTitle({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final Widget text = Text(
      title,
      style: Theme.of(context).textTheme.titleLarge,
    );
    if (trailing == null) return text;
    return Row(
      children: [
        Expanded(child: text),
        trailing!,
      ],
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
            prefixIcon: const Icon(Icons.directions_car_filled_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: carColorController,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('Car Color'),
            prefixIcon: const Icon(Icons.palette_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: licensePlateController,
          validator: validator,
          decoration: InputDecoration(
            labelText: context.l10n.text('License Plate'),
            prefixIcon: const Icon(Icons.pin_outlined),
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
  final bool emphasized;

  const _SummaryLine({
    required this.label,
    required this.amount,
    this.valueColor,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TextStyle? labelStyle = emphasized
        ? textTheme.titleMedium
        : textTheme.bodyMedium;
    final TextStyle? valueStyle = emphasized
        ? textTheme.titleMedium?.copyWith(color: AppColors.secondary)
        : textTheme.bodyMedium?.copyWith(color: valueColor);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: Text(label, style: labelStyle)),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Text(
                SaudiFormatters.formatSarSigned(
                  amount,
                  arabic: context.l10n.isArabic,
                  arabicNumerals: context.l10n.isArabic,
                ),
                textAlign: TextAlign.end,
                style: valueStyle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _OrderItemsCard extends StatelessWidget {
  const _OrderItemsCard({required this.items});

  final List<CartItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Column(
          children: [
            for (int index = 0; index < items.length; index++) ...[
              if (index > 0) const Divider(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${items[index].quantity}×',
                      style: textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.text(items[index].item.localizedName(arabic)),
                          style: textTheme.titleSmall,
                        ),
                        if (items[index].selectedOptions.isNotEmpty)
                          Text(
                            items[index].selectedOptions
                                .map(
                                  (option) => l10n.text(
                                    items[index].item.optionLabel(
                                      option,
                                      arabic,
                                    ),
                                  ),
                                )
                                .join(arabic ? '، ' : ', '),
                            style: textTheme.bodySmall,
                          ),
                        if (items[index].specialInstructions.trim().isNotEmpty)
                          Text(
                            '${l10n.text('Special instructions')}: ${items[index].specialInstructions.trim()}',
                            style: textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    flex: 2,
                    child: Text(
                      SaudiFormatters.formatSar(
                        items[index].total,
                        arabic: arabic,
                        arabicNumerals: arabic,
                      ),
                      textAlign: TextAlign.end,
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PromoCodeField extends StatelessWidget {
  const _PromoCodeField({
    required this.controller,
    required this.appliedCode,
    required this.statusMessage,
    required this.onApply,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String? appliedCode;
  final String? statusMessage;
  final VoidCallback onApply;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.characters,
                onChanged: onChanged,
                onSubmitted: (_) => onApply(),
                decoration: InputDecoration(
                  labelText: l10n.text('Promo Code / Coupon'),
                  hintText: l10n.text('Enter code'),
                  prefixIcon: const Icon(Icons.local_offer_outlined),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              height: 56,
              child: OutlinedButton(
                onPressed: onApply,
                child: Text(l10n.text('Apply')),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (statusMessage != null)
          Text(
            statusMessage!,
            style: textTheme.bodySmall?.copyWith(
              color: appliedCode != null
                  ? AppColors.success
                  : Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          Text(
            l10n.text('Use DEMO10 for SAR 10 off (demo only).'),
            style: textTheme.bodySmall,
          ),
      ],
    );
  }
}
