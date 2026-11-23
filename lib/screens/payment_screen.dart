import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../providers/cart_provider.dart';
import '../providers/loyalty_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';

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

  @override
  void initState() {
    super.initState();
    final checkoutMethod = widget.order['payment_method']?.toString();
    if (const {
      'Visa / Mastercard',
      'Apple Pay',
      'Google Pay',
    }.contains(checkoutMethod)) {
      _selectedPaymentMethod = checkoutMethod!;
    }
  }

  double get _total => (widget.order['total_sar'] as num?)?.toDouble() ?? 0;
  bool get _isCardPayment => _selectedPaymentMethod == 'Visa / Mastercard';

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  String? _validateCardNumber(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length < 13 || digits.length > 19) {
      return context.l10n.text('Enter a card number with 13 to 19 digits.');
    }
    return null;
  }

  String? _validateExpiry(String? value) {
    if (!RegExp(r'^(0[1-9]|1[0-2])\/\d{2}$').hasMatch(value ?? '')) {
      return context.l10n.text('Enter the expiry date as MM/YY.');
    }
    return null;
  }

  String? _validateCvv(String? value) {
    if (!RegExp(r'^\d{3,4}$').hasMatch(value ?? '')) {
      return context.l10n.text('Enter a 3 or 4 digit security code.');
    }
    return null;
  }

  Future<void> _payAndConfirm() async {
    if (_isCardPayment && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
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
    final colors = Theme.of(context).colorScheme;
    final paymentOptions = [
      (label: 'Google Pay', icon: Icons.account_balance_wallet_outlined),
      (label: 'Apple Pay', icon: Icons.phone_iphone_rounded),
      (label: 'Visa / Mastercard', icon: Icons.credit_card_rounded),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Payment'))),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.l10n.text('Choose a payment method'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: paymentOptions.map((option) {
                          final selected =
                              _selectedPaymentMethod == option.label;
                          return SizedBox(
                            width: constraints.maxWidth < 440
                                ? (constraints.maxWidth > 40
                                      ? constraints.maxWidth - 40
                                      : constraints.maxWidth)
                                : 176,
                            child: OutlinedButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => setState(() {
                                      _selectedPaymentMethod = option.label;
                                    }),
                              icon: Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : option.icon,
                              ),
                              label: Text(option.label),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 54),
                                backgroundColor: selected
                                    ? colors.primaryContainer
                                    : null,
                                foregroundColor: selected
                                    ? colors.onPrimaryContainer
                                    : null,
                                side: BorderSide(
                                  color: selected
                                      ? colors.primary
                                      : colors.outlineVariant,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Card(
                        color: AppColors.secondary.withValues(alpha: 0.08),
                        child: ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: Text(context.l10n.text('Demo payment only')),
                          subtitle: Text(
                            context.l10n.text(
                              'Payment choices save a local demo order only. No real payment is processed. Do not enter real card details.',
                            ),
                          ),
                        ),
                      ),
                      if (_isCardPayment) ...[
                        const SizedBox(height: 24),
                        Text(
                          context.l10n.text('Card details'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _cardNumberController,
                          keyboardType: TextInputType.number,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          autofillHints: const [],
                          enableSuggestions: false,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(19),
                          ],
                          validator: _validateCardNumber,
                          decoration: InputDecoration(
                            labelText: context.l10n.text('Card Number'),
                            hintText: '4000 1234 5678 9010',
                            prefixIcon: Icon(Icons.credit_card_rounded),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _expiryController,
                                keyboardType: TextInputType.number,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.left,
                                autofillHints: const [],
                                enableSuggestions: false,
                                inputFormatters: const [_ExpiryDateFormatter()],
                                validator: _validateExpiry,
                                decoration: InputDecoration(
                                  labelText: context.l10n.text(
                                    'Expiry Date (MM/YY)',
                                  ),
                                  hintText: '12/30',
                                  prefixIcon: Icon(
                                    Icons.calendar_month_outlined,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _cvvController,
                                keyboardType: TextInputType.number,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.left,
                                autofillHints: const [],
                                enableSuggestions: false,
                                obscureText: true,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(4),
                                ],
                                validator: _validateCvv,
                                decoration: InputDecoration(
                                  labelText: context.l10n.text('CVV'),
                                  hintText: '123',
                                  prefixIcon: Icon(Icons.lock_outline_rounded),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.receipt_long_outlined),
                          title: Text(context.l10n.text('Order total')),
                          trailing: Text(
                            SaudiFormatters.formatSar(
                              _total,
                              arabic: context.l10n.isArabic,
                            ),
                            style: Theme.of(context).textTheme.titleMedium,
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
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _payAndConfirm,
                icon: _isSubmitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.lock_rounded),
                label: Text(
                  _isCardPayment
                      ? context.l10n.text('Pay & Confirm Order')
                      : context.l10n.text('Confirm Order (Demo)'),
                ),
              ),
            ),
          ),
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

Future<void> completeLocalDemoOrder(
  BuildContext context, {
  required Map<String, dynamic> order,
  required List<Map<String, dynamic>> items,
}) async {
  await AdminRepository.demo().saveDemoOrder(order: order, items: items);
  if (!context.mounted) return;

  context.read<CartProvider>().clear();
  context.read<LoyaltyProvider>().clearRedeemedReward();
  await showDemoOrderSuccessDialog(
    context,
    orderNumber: order['order_number']?.toString() ?? 'DEMO',
    total: (order['total_sar'] as num?)?.toDouble() ?? 0,
  );
  if (context.mounted) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

Future<void> showDemoOrderSuccessDialog(
  BuildContext context, {
  required String orderNumber,
  required double total,
}) async {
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
      title: Text(context.l10n.text('Order confirmed')),
      content: Text(
        context.l10n.isArabic
            ? 'حُفظ الطلب التجريبي $orderNumber في إدارة المطعم > الطلبات.\n'
                  'الإجمالي: ${SaudiFormatters.formatSar(total, arabic: true)}\n\n'
                  'لم تتم أي عملية دفع.'
            : 'Demo order $orderNumber was saved to Admin > Orders.\n'
                  'Total: ${SaudiFormatters.formatSar(total)}\n\n'
                  'No payment was processed.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(context.l10n.text('Back to Home')),
        ),
      ],
    ),
  );
}
