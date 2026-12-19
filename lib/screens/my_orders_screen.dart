import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/customer_orders_service.dart';
import '../data/supabase_config.dart';
import '../l10n/app_localizations.dart';
import '../models/branch_hours.dart';
import '../models/customer_order.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/reorder.dart';
import '../utils/saudi_formatters.dart';
import '../widgets/section_header.dart';

/// The customer's orders: live status for orders the restaurant is working
/// on, and one tap to order a past order again.
class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key, this.service, this.refreshEvery});

  /// Defaults to [SupabaseConfig.customerOrdersService].
  final CustomerOrdersService? service;

  /// How often the list checks for new statuses while it is open.
  final Duration? refreshEvery;

  static const Duration defaultRefresh = Duration(seconds: 15);

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  late final CustomerOrdersService _service =
      widget.service ?? SupabaseConfig.customerOrdersService;
  List<CustomerOrder>? _orders;
  Object? _error;
  Timer? _timer;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(
      widget.refreshEvery ?? MyOrdersScreen.defaultRefresh,
      (_) => _load(quiet: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (_loading) return;
    _loading = true;
    try {
      final orders = await _service.myOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      // A quiet refresh keeps showing the last list if the network drops.
      if (!quiet || _orders == null) setState(() => _error = error);
    } finally {
      _loading = false;
    }
  }

  void _orderAgain(CustomerOrder order) {
    final l10n = context.l10n;
    final result = reorderInto(
      context.read<CartProvider>(),
      context.read<CatalogProvider>().items,
      order,
    );
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (result.addedCount == 0) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.text('None of these dishes are available right now.'),
          ),
        ),
      );
      return;
    }
    final added = l10n.isArabic
        ? 'أضفنا ${result.addedCount} ${result.addedCount == 1 ? 'طبق' : 'أطباق'} إلى السلة بأسعار اليوم.'
        : 'Added ${result.addedCount} ${result.addedCount == 1 ? 'dish' : 'dishes'} to your cart at today\'s prices.';
    final skipped = result.skipped.isEmpty
        ? ''
        : l10n.isArabic
        ? ' لم يعد متوفرًا: ${result.skipped.join('، ')}.'
        : ' No longer available: ${result.skipped.join(', ')}.';
    messenger.showSnackBar(SnackBar(content: Text('$added$skipped')));
    Navigator.of(context).pushNamed('/cart');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('My orders'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    final orders = _orders;
    if (orders == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (orders == null) {
      final error = _error;
      return Center(
        child: StatusMessage(
          icon: Icons.wifi_off_rounded,
          title: l10n.text('Could not load your orders'),
          message: l10n.text(
            error is CustomerOrdersException
                ? error.message
                : 'Please check your connection and try again.',
          ),
          actionLabel: l10n.text('Try again'),
          actionIcon: Icons.refresh_rounded,
          onAction: _load,
        ),
      );
    }
    final active = orders.where((order) => order.isOpen).toList();
    final past = orders.where((order) => !order.isOpen).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.section,
        ),
        children: [
          if (_service.isDemo)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                l10n.text(
                  'Demo: these orders stay on this phone. Nothing is sent to the restaurant. Change a status in Admin > Orders to see it update here.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (orders.isEmpty)
            StatusMessage(
              icon: Icons.receipt_long_outlined,
              title: l10n.text('No orders yet'),
              message: l10n.text(
                'Orders you place from this phone appear here, so you can follow them and order again.',
              ),
            ),
          if (active.isNotEmpty) ...[
            SectionHeader(title: l10n.text('In progress')),
            const SizedBox(height: AppSpacing.sm),
            for (final order in active)
              _OrderCard(order: order, onOrderAgain: _orderAgain),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (past.isNotEmpty) ...[
            SectionHeader(title: l10n.text('Past orders')),
            const SizedBox(height: AppSpacing.sm),
            for (final order in past)
              _OrderCard(order: order, onOrderAgain: _orderAgain),
          ],
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onOrderAgain});

  final CustomerOrder order;
  final ValueChanged<CustomerOrder> onOrderAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    final dishes = order.lines
        .where((line) => !line.isFreeOffer)
        .map((line) => '${line.quantity} × ${line.name}')
        .join(arabic ? '، ' : ', ');
    return Card(
      key: ValueKey('customer-order-${order.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.orderNumber,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                OrderStatusChip(status: order.status),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${formatSaudiDateTime(order.createdAt, arabic: arabic)} · '
              '${l10n.text(order.fulfillmentType)} · '
              '${SaudiFormatters.formatSar(order.total, arabic: arabic)}',
              style: theme.textTheme.bodySmall,
            ),
            if (dishes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                dishes,
                style: theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (order.isOpen) ...[
              const SizedBox(height: AppSpacing.md),
              OrderProgress(order: order),
            ] else if (order.isCancelled) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.text(orderStatusHint('cancelled', order.fulfillmentType)),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (order.lines.any((line) => !line.isFreeOffer)) ...[
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: OutlinedButton.icon(
                  onPressed: () => onOrderAgain(order),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(l10n.text('Order again')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The steps of an order, with a tick and time for each step reached.
class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, required this.order});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    final steps = order.steps;
    final current = order.currentStep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.text(orderStatusHint(order.status, order.fulfillmentType)),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var index = 0; index < steps.length; index++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Icon(
                  index < current
                      ? Icons.check_circle_rounded
                      : index == current
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: index <= current
                      ? (index == current
                            ? AppColors.primary
                            : AppColors.success)
                      : AppColors.textMuted.withValues(alpha: 0.5),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.text(orderStatusName(steps[index])),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: index == current
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: index <= current ? null : AppColors.textMuted,
                    ),
                  ),
                ),
                if (index <= current && order.reachedAt(steps[index]) != null)
                  Text(
                    formatSaudiTime(
                      order.reachedAt(steps[index])!,
                      arabic: arabic,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A small colored label with an order's status.
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      'completed' || 'ready' || 'out_for_delivery' => AppColors.success,
      'cancelled' => Theme.of(context).colorScheme.error,
      'confirmed' || 'preparing' => AppColors.primary,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        context.l10n.text(orderStatusName(status)),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
