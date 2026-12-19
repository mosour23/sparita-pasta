import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/restaurant_branch.dart';
import '../providers/cart_provider.dart';
import '../providers/loyalty_provider.dart';
import '../providers/restaurant_info_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';
import '../utils/vat.dart';
import '../widgets/contact_social_section.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.order, required this.items});

  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> items;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cardNumberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  bool _isSubmitting = false;
  String _selectedPaymentMethod = 'Visa / Mastercard';

  double get _total => (widget.order['total_sar'] as num?)?.toDouble() ?? 0;
  bool get _isCardPayment =>
      const {'Mada', 'Visa / Mastercard'}.contains(_selectedPaymentMethod);

  @override
  void initState() {
    super.initState();
    final requestedMethod = widget.order['payment_method']?.toString();
    if (const {
      'Mada',
      'Google Pay',
      'Apple Pay',
      'Visa / Mastercard',
    }.contains(requestedMethod)) {
      _selectedPaymentMethod = requestedMethod!;
    }
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  String? _validateCardNumber(BuildContext context, String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length < 13 || digits.length > 19) {
      return context.l10n.text('Enter a card number with 13 to 19 digits.');
    }
    return null;
  }

  String? _validateExpiry(BuildContext context, String? value) {
    if (!RegExp(r'^(0[1-9]|1[0-2])\/\d{2}$').hasMatch(value ?? '')) {
      return context.l10n.text('Enter the expiry date as MM/YY.');
    }
    return null;
  }

  String? _validateCvv(BuildContext context, String? value) {
    if (!RegExp(r'^\d{3,4}$').hasMatch(value ?? '')) {
      return context.l10n.text('Enter a 3 or 4 digit security code.');
    }
    return null;
  }

  Future<void> _payAndConfirm() async {
    if (_isCardPayment && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _isSubmitting = true);
    try {
      await completeLocalDemoOrder(
        context,
        order: {...widget.order, 'payment_method': _selectedPaymentMethod},
        items: widget.items,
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

  @override
  Widget build(BuildContext context) {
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
        borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.error,
          width: 1.5,
        ),
      ),
    );
    final paymentOptions = <({String method, String label, IconData icon})>[
      (
        method: 'Mada',
        label: context.l10n.text('Mada card'),
        icon: Icons.credit_card_rounded,
      ),
      (
        method: 'Visa / Mastercard',
        label: context.l10n.text('Cards'),
        icon: Icons.credit_card_rounded,
      ),
      (
        method: 'Apple Pay',
        label: 'Apple Pay',
        icon: Icons.phone_iphone_rounded,
      ),
      (
        method: 'Google Pay',
        label: 'Google Pay',
        icon: Icons.account_balance_wallet_outlined,
      ),
    ];

    return Theme(
      data: Theme.of(context).copyWith(inputDecorationTheme: inputTheme),
      child: Scaffold(
        appBar: AppBar(title: Text(context.l10n.text('Payment'))),
        body: SafeArea(
          top: false,
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Form(
                  key: _formKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double tileWidth = constraints.maxWidth >= 460
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;

                      final Widget expiryField = TextFormField(
                        controller: _expiryController,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        autofillHints: const [],
                        enableSuggestions: false,
                        inputFormatters: const [_ExpiryDateFormatter()],
                        validator: (value) => _validateExpiry(context, value),
                        decoration: InputDecoration(
                          labelText: context.l10n.text('Expiry date'),
                          hintText: context.l10n.text('Expiry date hint'),
                          prefixIcon: const Icon(Icons.calendar_month_outlined),
                        ),
                      );
                      final Widget securityCodeField = TextFormField(
                        controller: _cvvController,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        autofillHints: const [],
                        enableSuggestions: false,
                        obscureText: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        validator: (value) => _validateCvv(context, value),
                        decoration: InputDecoration(
                          labelText: context.l10n.text('Security code'),
                          hintText: context.l10n.text('Security code hint'),
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                        ),
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.l10n.text('Choose a payment method'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: paymentOptions.map((option) {
                              final bool selected =
                                  _selectedPaymentMethod == option.method;
                              return SizedBox(
                                width: tileWidth,
                                child: _PaymentMethodTile(
                                  label: option.label,
                                  badge: option.method == 'Mada'
                                      ? context.l10n.text('Mada')
                                      : null,
                                  icon: option.icon,
                                  selected: selected,
                                  onTap: _isSubmitting
                                      ? null
                                      : () => setState(() {
                                          _selectedPaymentMethod =
                                              option.method;
                                        }),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),
                          Card(
                            color: AppColors.secondary.withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              leading: const Icon(Icons.info_outline_rounded),
                              title: Text(
                                context.l10n.text('Demo payment only'),
                              ),
                              subtitle: Text(
                                context.l10n.text(
                                  'Payment choices save a local demo order only. No real payment is processed. Do not enter real card details.',
                                ),
                              ),
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: _isCardPayment
                                ? Column(
                                    key: const ValueKey('card-fields'),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const SizedBox(height: 22),
                                      Text(
                                        context.l10n.text('Card details'),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _cardNumberController,
                                        textDirection: TextDirection.ltr,
                                        keyboardType: TextInputType.number,
                                        autofillHints: const [],
                                        enableSuggestions: false,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(19),
                                        ],
                                        validator: (value) =>
                                            _validateCardNumber(context, value),
                                        decoration: InputDecoration(
                                          labelText: context.l10n.text(
                                            _selectedPaymentMethod == 'Mada'
                                                ? 'Mada card number'
                                                : 'Card number',
                                          ),
                                          hintText: context.l10n.text(
                                            'Card number hint',
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.credit_card_rounded,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      if (constraints.maxWidth >= 420)
                                        Row(
                                          children: [
                                            Expanded(child: expiryField),
                                            const SizedBox(width: 12),
                                            Expanded(child: securityCodeField),
                                          ],
                                        )
                                      else ...[
                                        expiryField,
                                        const SizedBox(height: 14),
                                        securityCodeField,
                                      ],
                                    ],
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('no-card-fields'),
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _PaymentBottomBar(
          total: _total,
          isSubmitting: _isSubmitting,
          onPressed: _payAndConfirm,
        ),
      ),
    );
  }
}

Future<void> completeLocalDemoOrder(
  BuildContext context, {
  required Map<String, dynamic> order,
  required List<Map<String, dynamic>> items,
}) async {
  await AdminRepository.demo().saveDemoOrder(order: order, items: items);
  if (!context.mounted) return;

  context.read<CartProvider>().clear();
  context.read<LoyaltyProvider>()
    ..demoOrderCompleted()
    ..clearRedeemedReward();
  final track = await showDemoOrderSuccessDialog(
    context,
    order: order,
    items: items,
  );
  if (context.mounted) {
    final navigator = Navigator.of(context)..popUntil((route) => route.isFirst);
    if (track) navigator.pushNamed('/my-orders');
  }
}

/// Returns true when the customer chose to follow the order.
Future<bool> showDemoOrderSuccessDialog(
  BuildContext context, {
  required Map<String, dynamic> order,
  List<Map<String, dynamic>> items = const [],
  bool isDemo = true,
}) async {
  final orderNumber = order['order_number']?.toString() ?? 'DEMO';
  final total = (order['total_sar'] as num?)?.toDouble() ?? 0;
  final customerName = order['customer_name']?.toString().trim() ?? '';
  final customerPhone = order['customer_phone']?.toString().trim() ?? '';
  final deliveryAddress = order['delivery_address']?.toString().trim();
  final isArabicLocale = context.l10n.isArabic;
  final matchingBranches = restaurantBranches.where(
    (branch) => branch.id == order['branch_id']?.toString(),
  );
  final branchName = matchingBranches.isNotEmpty
      ? matchingBranches.first.localizedName(isArabicLocale)
      : order['branch_name']?.toString().trim() ?? '';
  final fulfillment = order['fulfillment_type']?.toString().trim() ?? '';
  final details = order['delivery_details'];
  final tableNumber = int.tryParse(
    (details is Map ? details['table_number'] : null)?.toString() ??
        order['table_number']?.toString() ??
        '',
  );
  final paymentMethod = order['payment_method']?.toString().trim() ?? '';
  final isArabic = context.l10n.isArabic;
  final double vat =
      (order['vat_sar'] as num?)?.toDouble() ??
      VatBreakdown.fromInclusiveTotal(total).vat;
  final String vatNumber =
      Provider.of<RestaurantInfoProvider?>(
        context,
        listen: false,
      )?.info.vatNumber ??
      '';

  final track = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: const Icon(
        Icons.check_circle_rounded,
        color: AppColors.success,
        size: 52,
      ),
      title: Text(context.l10n.text('Order confirmed')),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.l10n.text(
                  isDemo
                      ? 'Demo only: this order was not sent to the restaurant and no payment was taken.'
                      : tableNumber != null
                      ? 'Your order was sent to the kitchen. Pay at your table.'
                      : 'Your order was sent to the restaurant. Pay when you receive it.',
                ),
              ),
              const SizedBox(height: 12),
              _ConfirmationValue(
                label: context.l10n.text(
                  isDemo ? 'Demo reference' : 'Order number',
                ),
                value: orderNumber,
                direction: TextDirection.ltr,
                singleLine: true,
              ),
              if (branchName.isNotEmpty)
                _ConfirmationValue(
                  label: context.l10n.text('Restaurant branch'),
                  value: context.l10n.text(branchName),
                  singleLine: true,
                ),
              if (fulfillment.isNotEmpty)
                _ConfirmationValue(
                  label: context.l10n.text('Order type'),
                  value: context.l10n.text(fulfillment),
                ),
              if (tableNumber != null)
                _ConfirmationValue(
                  label: context.l10n.text('Your table'),
                  value: context.l10n.tableNumber(tableNumber),
                  singleLine: true,
                ),
              if (paymentMethod.isNotEmpty)
                _ConfirmationValue(
                  label: context.l10n.text('Payment Method'),
                  value: context.l10n.text(paymentMethod),
                ),
              _ConfirmationValue(
                label: context.l10n.text('Full name'),
                value: customerName,
              ),
              _ConfirmationValue(
                label: context.l10n.text('Contact phone'),
                value: customerPhone,
                direction: TextDirection.ltr,
                singleLine: true,
              ),
              if (deliveryAddress?.isNotEmpty == true)
                _ConfirmationValue(
                  label: context.l10n.text('Delivery address'),
                  value: deliveryAddress!,
                ),
              const Divider(height: 20),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${item['quantity'] ?? 1} × ${context.l10n.text(item['item_name_snapshot']?.toString() ?? '')}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        SaudiFormatters.formatSar(
                          (item['line_total_sar'] as num?)?.toDouble() ?? 0,
                          arabic: isArabic,
                          arabicNumerals: isArabic,
                        ),
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
              if (items.isNotEmpty) const SizedBox(height: 6),
              _ConfirmationValue(
                label: context.l10n.text('VAT 15%'),
                value: SaudiFormatters.formatSar(
                  vat,
                  arabic: isArabic,
                  arabicNumerals: isArabic,
                ),
                direction: TextDirection.ltr,
              ),
              _ConfirmationValue(
                label: context.l10n.text('Total incl. VAT'),
                value: SaudiFormatters.formatSar(
                  total,
                  arabic: isArabic,
                  arabicNumerals: isArabic,
                ),
                direction: TextDirection.ltr,
                emphasized: true,
              ),
              if (vatNumber.isNotEmpty) ...[
                const SizedBox(height: 6),
                VatNumberText(vatNumber: vatNumber),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(context.l10n.text('Track my order')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(context.l10n.text('Back to Home')),
        ),
      ],
    ),
  );
  return track ?? false;
}

class _ConfirmationValue extends StatelessWidget {
  const _ConfirmationValue({
    required this.label,
    required this.value,
    this.direction,
    this.singleLine = false,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final TextDirection? direction;
  final bool singleLine;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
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
              textDirection: direction ?? Directionality.of(context),
              child: Text(
                value,
                maxLines: singleLine ? 1 : null,
                overflow: singleLine
                    ? TextOverflow.ellipsis
                    : TextOverflow.clip,
                style: emphasized
                    ? Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String label;
  final String? badge;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(16);

    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 68),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.07)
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
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(
                        alpha: selected ? 0.12 : 0.07,
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      icon,
                      color: selected ? AppColors.primary : AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        badge!,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? AppColors.primary
                        : AppColors.subtle.withValues(alpha: 0.8),
                    size: 22,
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

class _PaymentBottomBar extends StatelessWidget {
  const _PaymentBottomBar({
    required this.total,
    required this.isSubmitting,
    required this.onPressed,
  });

  final double total;
  final bool isSubmitting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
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
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.text('Order total'),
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
                        onPressed: isSubmitting ? null : onPressed,
                        icon: isSubmitting
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.lock_rounded),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            context.l10n.text('Pay & Confirm Order'),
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

class _ExpiryDateFormatter extends TextInputFormatter {
  const _ExpiryDateFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 4 ? digits.substring(0, 4) : digits;
    final text = limited.length > 2
        ? '${limited.substring(0, 2)}/${limited.substring(2)}'
        : limited;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
