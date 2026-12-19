import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/branch_hours.dart';
import '../models/customer_order.dart';
import '../models/dish_rating.dart';
import '../models/food_item_model.dart';
import '../models/reservation.dart';
import '../providers/branch_provider.dart';
import '../providers/catalog_provider.dart';
import '../reports/sales_report.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/app_clock.dart';
import '../utils/saudi_formatters.dart';

/// Everything the dashboard shows, loaded together.
class _DashboardData {
  const _DashboardData({
    required this.orders,
    required this.ratings,
    required this.reservations,
    required this.isSample,
    required this.loadedAt,
  });

  final List<ReportOrder> orders;
  final List<DishRating> ratings;
  final List<Reservation> reservations;

  /// True in demo mode before any demo order exists: the figures are made up.
  final bool isSample;
  final DateTime loadedAt;
}

/// Admin > Dashboard: today's figures at a glance, the last week's best
/// sellers and busy hours, ratings and bookings, and a report builder the
/// owner can copy into Excel or Google Sheets.
class AdminDashboardTab extends StatefulWidget {
  const AdminDashboardTab({super.key, required this.repository});

  final AdminRepository repository;

  /// How many days the overview loads. Reports inside this window reuse it.
  static const int overviewDays = 62;

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  late Future<_DashboardData> _future = _load();

  Future<_DashboardData> _load() async {
    final now = appNow();
    final today = saudiToday(now);
    final from = startOfSaudiDay(
      today.subtract(const Duration(days: AdminDashboardTab.overviewDays - 1)),
    );
    final to = startOfSaudiDay(today.add(const Duration(days: 1)));
    final repository = widget.repository;
    final results = await Future.wait<Object>([
      repository.reportOrders(fromUtc: from, toUtc: to),
      // Ratings and bookings are extras: the dashboard still shows sales if
      // they can't be read.
      repository.ratings().catchError((_) => <DishRating>[]),
      repository.reservations().catchError((_) => <Map<String, dynamic>>[]),
    ]);
    var orders = (results[0] as List<Map<String, dynamic>>)
        .map(ReportOrder.fromMap)
        .toList();
    var isSample = false;
    if (repository.isDemo && orders.isEmpty && mounted) {
      orders = _sampleOrders(now);
      isSample = true;
    }
    return _DashboardData(
      orders: orders,
      ratings: results[1] as List<DishRating>,
      reservations: (results[2] as List<Map<String, dynamic>>)
          .map(Reservation.fromMap)
          .toList(),
      isSample: isSample,
      loadedAt: now,
    );
  }

  List<ReportOrder> _sampleOrders(DateTime now) {
    final menu = context.read<CatalogProvider>().items;
    final branches = context.read<BranchProvider>().branches;
    return sampleReportOrders(
      now,
      dishes: [
        for (final item in menu.take(12))
          (id: item.id, name: item.name, price: item.price),
      ],
      branchIds: [for (final branch in branches) branch.id],
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 40),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.text('Could not load the dashboard'),
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.text('Try again')),
                  ),
                ],
              ),
            ),
          );
        }
        final data = snapshot.data!;
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _future;
          },
          child: ListView(
            key: const ValueKey('admin-dashboard'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (data.isSample)
                _InfoBanner(
                  text: l10n.text(
                    'Sample figures for the demo. Real figures appear here once orders arrive.',
                  ),
                ),
              _Overview(data: data),
              const SizedBox(height: AppSpacing.xxl),
              _ReportBuilder(
                repository: widget.repository,
                overview: data,
                now: data.loadedAt,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.warning),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.data});

  final _DashboardData data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final summary = summarizeDashboard(data.orders, data.loadedAt);
    String sar(double value) =>
        SaudiFormatters.formatSar(value, arabic: arabic);
    // Today so far against yesterday up to the same time.
    final change = summary.yesterdaySoFarSales == 0
        ? null
        : (summary.todaySales - summary.yesterdaySoFarSales) /
              summary.yesterdaySoFarSales *
              100;
    final visibleRatings = data.ratings.where((rating) => !rating.isHidden);
    final ratingCount = visibleRatings.length;
    final ratingAverage = ratingCount == 0
        ? 0.0
        : visibleRatings.fold(0, (sum, rating) => sum + rating.stars) /
              ratingCount;
    final lowRatings = visibleRatings.where((rating) => rating.stars <= 2);
    final today = saudiToday(data.loadedAt);
    final activeBookings = data.reservations.where(
      (booking) => booking.status == 'pending' || booking.status == 'confirmed',
    );
    final todayBookings = activeBookings.where(
      (booking) =>
          DateTime.utc(
            booking.date.year,
            booking.date.month,
            booking.date.day,
          ) ==
          today,
    );
    final upcomingBookings = activeBookings.where(
      (booking) => DateTime.utc(
        booking.date.year,
        booking.date.month,
        booking.date.day,
      ).isAfter(today),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: l10n.text('Today'),
          trailing: formatSaudiDate(data.loadedAt, arabic: arabic),
        ),
        _TileGrid(
          tiles: [
            _Tile(
              key: const ValueKey('tile-today-sales'),
              label: l10n.text('Sales today'),
              value: sar(summary.todaySales),
              note: change == null
                  ? null
                  : arabic
                  ? '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}٪ عن نفس الوقت أمس'
                  : '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}% vs this time yesterday',
              noteColor: change == null || change >= 0
                  ? AppColors.success
                  : Theme.of(context).colorScheme.error,
            ),
            _Tile(
              label: l10n.text('Orders today'),
              value: '${summary.todayOrders}',
              note: arabic
                  ? 'أمس: ${summary.yesterdayOrders}'
                  : 'Yesterday: ${summary.yesterdayOrders}',
            ),
            _Tile(
              label: l10n.text('Average order'),
              value: sar(summary.todayAverage),
            ),
            _Tile(
              label: l10n.text('In progress now'),
              value: '${summary.openOrders}',
              note: l10n.text('Orders not completed yet'),
            ),
            _Tile(
              label: l10n.text('Last 7 days'),
              value: sar(summary.weekSales),
            ),
            _Tile(
              label: l10n.text('This month'),
              value: sar(summary.monthSales),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        _SectionTitle(title: l10n.text('Best sellers, last 7 days')),
        _Panel(
          child: summary.topDishes.isEmpty
              ? Text(l10n.text('No orders in the last 7 days.'))
              : Column(
                  children: [
                    for (final row in summary.topDishes)
                      _BarRow(
                        label: _dishName(context, row),
                        value: arabic
                            ? '${row.dishes} طبق · ${sar(row.sales)}'
                            : '${row.dishes} sold · ${sar(row.sales)}',
                        fraction: summary.topDishes.first.dishes == 0
                            ? 0
                            : row.dishes / summary.topDishes.first.dishes,
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _SectionTitle(title: l10n.text('Busy hours, last 7 days')),
        _Panel(child: _BusyHours(hours: summary.busyHours)),
        const SizedBox(height: AppSpacing.xl),
        _SectionTitle(title: l10n.text('Order types, last 30 days')),
        _Panel(
          child: summary.orderTypes.isEmpty
              ? Text(l10n.text('No orders in the last 30 days.'))
              : Column(
                  children: [
                    for (final row in summary.orderTypes)
                      _BarRow(
                        label: l10n.text(row.key),
                        value: arabic
                            ? '${row.orders} طلب · ${sar(row.sales)}'
                            : '${row.orders} orders · ${sar(row.sales)}',
                        fraction: summary.orderTypes.first.orders == 0
                            ? 0
                            : row.orders / summary.orderTypes.first.orders,
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _SectionTitle(title: l10n.text('Ratings and bookings')),
        _TileGrid(
          tiles: [
            _Tile(
              label: l10n.text('Average rating'),
              value: ratingCount == 0
                  ? '-'
                  : '${ratingAverage.toStringAsFixed(1)} / 5',
              note: arabic
                  ? 'من $ratingCount تقييم'
                  : 'From $ratingCount ratings',
            ),
            _Tile(
              label: l10n.text('Low ratings'),
              value: '${lowRatings.length}',
              note: l10n.text('1 or 2 stars. Read them in Ratings.'),
              noteColor: lowRatings.isEmpty
                  ? null
                  : Theme.of(context).colorScheme.error,
            ),
            _Tile(
              label: l10n.text('Bookings today'),
              value: '${todayBookings.length}',
              note: arabic
                  ? '${todayBookings.fold(0, (sum, booking) => sum + booking.guests)} ضيوف'
                  : '${todayBookings.fold(0, (sum, booking) => sum + booking.guests)} guests',
            ),
            _Tile(
              label: l10n.text('Upcoming bookings'),
              value: '${upcomingBookings.length}',
            ),
          ],
        ),
      ],
    );
  }
}

String _dishName(BuildContext context, ReportRow row) {
  final arabic = context.l10n.isArabic;
  final item = context
      .read<CatalogProvider>()
      .items
      .where((FoodItemModel item) => item.id == row.key)
      .firstOrNull;
  if (item != null) return item.localizedName(arabic);
  return row.fallbackName.isEmpty ? row.key : row.fallbackName;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (trailing != null)
            Text(trailing!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: child,
      ),
    );
  }
}

class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.noteColor,
  });

  final String label;
  final String value;
  final String? note;
  final Color? noteColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(
                note!,
                style: theme.textTheme.bodySmall?.copyWith(color: noteColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.fraction,
  });

  final String label;
  final String value;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  value,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: AppColors.surfaceMuted,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BusyHours extends StatelessWidget {
  const _BusyHours({required this.hours});

  final List<int> hours;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final max = hours.fold(0, (best, value) => value > best ? value : best);
    if (max == 0) return Text(l10n.text('No orders in the last 7 days.'));
    var busiest = 0;
    for (var hour = 0; hour < 24; hour++) {
      if (hours[hour] > hours[busiest]) busiest = hour;
    }
    final busiestLabel = TimeOfDayMinutes.hm(busiest, 0).label(arabic: arabic);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          arabic
              ? 'أكثر وقت ازدحامًا: $busiestLabel (${hours[busiest]} طلب)'
              : 'Busiest: $busiestLabel (${hours[busiest]} orders)',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        Directionality(
          // Hours read left to right like a clock in both languages.
          textDirection: TextDirection.ltr,
          child: SizedBox(
            height: 90,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var hour = 0; hour < 24; hour++)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${TimeOfDayMinutes.hm(hour, 0).label(arabic: arabic)}: ${hours[hour]}',
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        height: 6 + 84 * hours[hour] / max,
                        decoration: BoxDecoration(
                          color: hour == busiest
                              ? AppColors.primary
                              : AppColors.subtle.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (final hour in const [0, 6, 12, 18])
                Expanded(
                  child: Text(
                    TimeOfDayMinutes.hm(hour, 0).storage,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ready made date ranges for reports.
enum _RangePreset {
  today,
  yesterday,
  last7,
  last30,
  thisMonth,
  lastMonth,
  custom,
}

const Map<_RangePreset, String> _presetNames = {
  _RangePreset.today: 'Today',
  _RangePreset.yesterday: 'Yesterday',
  _RangePreset.last7: 'Last 7 days',
  _RangePreset.last30: 'Last 30 days',
  _RangePreset.thisMonth: 'This month',
  _RangePreset.lastMonth: 'Last month',
  _RangePreset.custom: 'Choose dates',
};

class _ReportBuilder extends StatefulWidget {
  const _ReportBuilder({
    required this.repository,
    required this.overview,
    required this.now,
  });

  final AdminRepository repository;
  final _DashboardData overview;
  final DateTime now;

  @override
  State<_ReportBuilder> createState() => _ReportBuilderState();
}

class _ReportBuilderState extends State<_ReportBuilder> {
  _RangePreset _preset = _RangePreset.last7;
  late ReportQuery _query = _queryFor(_RangePreset.last7);
  late Future<ReportResult> _result = _run();

  DateTime get _today => saudiToday(widget.now);

  ReportQuery _queryFor(_RangePreset preset, {ReportQuery? base}) {
    final today = _today;
    final (from, to) = switch (preset) {
      _RangePreset.today => (today, today),
      _RangePreset.yesterday => (
        today.subtract(const Duration(days: 1)),
        today.subtract(const Duration(days: 1)),
      ),
      _RangePreset.last7 => (today.subtract(const Duration(days: 6)), today),
      _RangePreset.last30 => (today.subtract(const Duration(days: 29)), today),
      _RangePreset.thisMonth => (DateTime.utc(today.year, today.month), today),
      _RangePreset.lastMonth => (
        DateTime.utc(today.year, today.month - 1),
        DateTime.utc(today.year, today.month, 0),
      ),
      _RangePreset.custom => (base?.from ?? today, base?.to ?? today),
    };
    return (base ?? ReportQuery(from: from, to: to)).copyWith(
      from: from,
      to: to,
    );
  }

  Future<ReportResult> _run() async {
    final query = _query;
    final overviewStart = startOfSaudiDay(
      _today.subtract(const Duration(days: AdminDashboardTab.overviewDays - 1)),
    );
    List<ReportOrder> orders;
    if (widget.overview.isSample || !query.startUtc.isBefore(overviewStart)) {
      orders = widget.overview.orders;
    } else {
      final rows = await widget.repository.reportOrders(
        fromUtc: query.startUtc,
        toUtc: query.endUtc,
      );
      orders = rows.map(ReportOrder.fromMap).toList();
    }
    return runReport(orders, query);
  }

  void _update(ReportQuery query, {_RangePreset? preset}) {
    setState(() {
      if (preset != null) _preset = preset;
      _query = query;
      _result = _run();
    });
  }

  Future<void> _pickDates() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(_today.year, _today.month, _today.day),
      initialDateRange: DateTimeRange(
        start: DateTime(_query.from.year, _query.from.month, _query.from.day),
        end: DateTime(_query.to.year, _query.to.month, _query.to.day),
      ),
    );
    if (picked == null || !mounted) return;
    _update(
      _query.copyWith(
        from: DateTime.utc(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        ),
        to: DateTime.utc(picked.end.year, picked.end.month, picked.end.day),
      ),
      preset: _RangePreset.custom,
    );
  }

  String _rowLabel(ReportRow row) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    DateTime? date() => DateTime.tryParse(row.key);
    switch (_query.groupBy) {
      case ReportGrouping.day:
        final day = date();
        return day == null ? row.key : _dateLabel(day, arabic);
      case ReportGrouping.week:
        final day = date();
        if (day == null) return row.key;
        return arabic
            ? 'أسبوع ${_dateLabel(day, true)}'
            : 'Week of ${_dateLabel(day, false)}';
      case ReportGrouping.month:
        final day = DateTime.tryParse('${row.key}-01');
        if (day == null) return row.key;
        final month = formatSaudiDate(
          startOfSaudiDay(day),
          arabic: arabic,
        ).split(' ').last;
        return '$month ${day.year}';
      case ReportGrouping.hourOfDay:
        final hour = int.tryParse(row.key) ?? 0;
        return '${TimeOfDayMinutes.hm(hour, 0).label(arabic: arabic)} - '
            '${TimeOfDayMinutes.hm((hour + 1) % 24, 0).label(arabic: arabic)}';
      case ReportGrouping.weekday:
        return weekdayName(row.key, arabic: arabic);
      case ReportGrouping.dish:
        return _dishName(context, row);
      case ReportGrouping.branch:
        final branch = context
            .read<BranchProvider>()
            .branches
            .where((candidate) => candidate.id == row.key)
            .firstOrNull;
        if (branch != null) return branch.localizedName(arabic);
        return row.key.isEmpty ? l10n.text('No branch') : row.key;
      case ReportGrouping.orderType:
      case ReportGrouping.paymentMethod:
        return row.key.isEmpty ? '-' : l10n.text(row.key);
      case ReportGrouping.status:
        return l10n.text(orderStatusName(row.key));
    }
  }

  String _dateLabel(DateTime date, bool arabic) =>
      formatSaudiDate(startOfSaudiDay(date), arabic: arabic);

  Future<void> _copy(ReportResult result) async {
    final l10n = context.l10n;
    final csv = reportToCsv(
      result,
      label: _rowLabel,
      headers: [
        l10n.text(reportGroupingNames[_query.groupBy]!),
        l10n.text('Orders'),
        l10n.text('Sales (SAR)'),
        l10n.text('Average order (SAR)'),
        l10n.text('Dishes sold'),
        l10n.text('Cancelled'),
      ],
    );
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.text(
            'Report copied. Paste it into Excel, Google Sheets or a message.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    final branches = context.watch<BranchProvider>().branches;
    final types = <String>{
      'Delivery',
      'Personal Pickup',
      'Car Pickup',
      'Dine-in',
      for (final order in widget.overview.orders) order.fulfillmentType,
    }..removeWhere((type) => type.isEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(title: l10n.text('Make a report')),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in _RangePreset.values)
                    ChoiceChip(
                      key: ValueKey('report-range-${preset.name}'),
                      label: Text(l10n.text(_presetNames[preset]!)),
                      selected: _preset == preset,
                      onSelected: (_) {
                        if (preset == _RangePreset.custom) {
                          _pickDates();
                        } else {
                          _update(
                            _queryFor(preset, base: _query),
                            preset: preset,
                          );
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${_dateLabel(_query.from, arabic)}'
                '${_query.from == _query.to ? '' : ' - ${_dateLabel(_query.to, arabic)}'}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                key: const ValueKey('report-branch'),
                isExpanded: true,
                initialValue: _query.branchId ?? '',
                decoration: InputDecoration(labelText: l10n.text('Branch')),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(l10n.text('All branches')),
                  ),
                  for (final branch in branches)
                    DropdownMenuItem(
                      value: branch.id,
                      child: Text(
                        branch.localizedName(arabic),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => _update(
                  _query.copyWith(
                    branchId: () =>
                        value == null || value.isEmpty ? null : value,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                key: const ValueKey('report-type'),
                isExpanded: true,
                initialValue: _query.orderType ?? '',
                decoration: InputDecoration(labelText: l10n.text('Order type')),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(l10n.text('All order types')),
                  ),
                  for (final type in types)
                    DropdownMenuItem(value: type, child: Text(l10n.text(type))),
                ],
                onChanged: (value) => _update(
                  _query.copyWith(
                    orderType: () =>
                        value == null || value.isEmpty ? null : value,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<ReportGrouping>(
                key: const ValueKey('report-group'),
                isExpanded: true,
                initialValue: _query.groupBy,
                decoration: InputDecoration(labelText: l10n.text('Show by')),
                items: [
                  for (final grouping in ReportGrouping.values)
                    DropdownMenuItem(
                      value: grouping,
                      child: Text(l10n.text(reportGroupingNames[grouping]!)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) _update(_query.copyWith(groupBy: value));
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              FutureBuilder<ReportResult>(
                future: _result,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Text(
                      l10n.text(
                        'Could not make this report. Please try again.',
                      ),
                    );
                  }
                  return _ReportView(
                    result: snapshot.data!,
                    label: _rowLabel,
                    onCopy: () => _copy(snapshot.data!),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportView extends StatelessWidget {
  const _ReportView({
    required this.result,
    required this.label,
    required this.onCopy,
  });

  final ReportResult result;
  final String Function(ReportRow row) label;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    String sar(double value) =>
        SaudiFormatters.formatSar(value, arabic: arabic);
    final isDish = result.query.groupBy == ReportGrouping.dish;
    final max = result.maxRowSales;
    return Column(
      key: const ValueKey('report-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TileGrid(
          tiles: [
            _Tile(label: l10n.text('Sales'), value: sar(result.sales)),
            _Tile(label: l10n.text('Orders'), value: '${result.orders}'),
            _Tile(
              label: l10n.text('Average order'),
              value: sar(result.averageOrder),
            ),
            _Tile(label: l10n.text('Dishes sold'), value: '${result.dishes}'),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          arabic
              ? 'ملغاة: ${result.cancelled} · الضريبة: ${sar(result.vat)} · الخصومات: ${sar(result.discounts)} · رسوم التوصيل: ${sar(result.deliveryFees)}'
              : 'Cancelled: ${result.cancelled} · VAT: ${sar(result.vat)} · Discounts: ${sar(result.discounts)} · Delivery fees: ${sar(result.deliveryFees)}',
          style: theme.textTheme.bodySmall,
        ),
        Text(
          l10n.text(
            'Sales include VAT and count every order that was not cancelled.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        if (result.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Text(
              l10n.text('No orders match this report.'),
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final row in result.rows)
            _BarRow(
              label: label(row),
              value: isDish
                  ? (arabic
                        ? '${row.dishes} طبق · ${sar(row.sales)}'
                        : '${row.dishes} sold · ${sar(row.sales)}')
                  : (arabic
                        ? '${row.orders} طلب · ${sar(row.sales)}${row.cancelled > 0 ? ' · ${row.cancelled} ملغى' : ''}'
                        : '${row.orders} orders · ${sar(row.sales)}${row.cancelled > 0 ? ' · ${row.cancelled} cancelled' : ''}'),
              fraction: max == 0 ? 0 : row.sales / max,
            ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            key: const ValueKey('report-copy'),
            onPressed: result.rows.isEmpty ? null : onCopy,
            icon: const Icon(Icons.copy_rounded),
            label: Text(l10n.text('Copy for Excel')),
          ),
        ),
      ],
    );
  }
}
