import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/branch_hours.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/app_clock.dart';

/// What the owner chose in [BranchHoursDialog].
class BranchHoursChoice {
  const BranchHoursChoice({
    required this.weeklyHours,
    required this.ordersPaused,
  });

  /// Null means the branch takes orders at any time.
  final WeeklyHours? weeklyHours;
  final bool ordersPaused;

  /// The values to save in the `branches` table.
  Map<String, dynamic> toUpdate() => {
    'weekly_hours': weeklyHours?.toJson(),
    'orders_paused': ordersPaused,
  };
}

/// The hours the restaurant used before ordering hours existed.
const DayHours defaultDayHours = DayHours(
  open: TimeOfDayMinutes.hm(14, 0),
  close: TimeOfDayMinutes.hm(3, 0),
);

/// Admin > Branches > Ordering hours: when a branch takes orders on each day
/// (Saudi time), and a switch to pause orders right away.
class BranchHoursDialog extends StatefulWidget {
  const BranchHoursDialog({
    super.key,
    required this.branchName,
    required this.weeklyHours,
    required this.ordersPaused,
  });

  final String branchName;
  final WeeklyHours? weeklyHours;
  final bool ordersPaused;

  static Future<BranchHoursChoice?> show(
    BuildContext context, {
    required String branchName,
    required WeeklyHours? weeklyHours,
    required bool ordersPaused,
  }) => showDialog<BranchHoursChoice>(
    context: context,
    builder: (_) => BranchHoursDialog(
      branchName: branchName,
      weeklyHours: weeklyHours,
      ordersPaused: ordersPaused,
    ),
  );

  @override
  State<BranchHoursDialog> createState() => _BranchHoursDialogState();
}

class _BranchHoursDialogState extends State<BranchHoursDialog> {
  late bool _paused = widget.ordersPaused;
  late bool _useHours = widget.weeklyHours != null;
  late final Map<String, DayHours?> _days = {
    for (final key in weekdayKeys)
      key: widget.weeklyHours == null
          ? defaultDayHours
          : widget.weeklyHours![key],
  };
  late final Map<String, DayHours> _lastHours = {
    for (final key in weekdayKeys) key: _days[key] ?? defaultDayHours,
  };

  Future<void> _pick(String day, {required bool opening}) async {
    final current = _days[day] ?? _lastHours[day]!;
    final time = opening ? current.open : current.close;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: time.hour, minute: time.minute),
      helpText: context.l10n.text(opening ? 'Opens at' : 'Closes at'),
    );
    if (picked == null || !mounted) return;
    final value = TimeOfDayMinutes.hm(picked.hour, picked.minute);
    setState(() {
      final updated = opening
          ? DayHours(open: value, close: current.close)
          : DayHours(open: current.open, close: value);
      _days[day] = updated;
      _lastHours[day] = updated;
    });
  }

  void _copyToAll(String day) {
    final hours = _days[day];
    if (hours == null) return;
    setState(() {
      for (final key in weekdayKeys) {
        _days[key] = hours;
        _lastHours[key] = hours;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(
        arabic
            ? 'ساعات الطلب: ${widget.branchName}'
            : 'Ordering hours: ${widget.branchName}',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                key: const ValueKey('pause-orders-switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.text('Pause orders now')),
                subtitle: Text(
                  l10n.text(
                    'Customers cannot order from this branch until you turn this off.',
                  ),
                ),
                value: _paused,
                onChanged: (value) => setState(() => _paused = value),
              ),
              const Divider(),
              SwitchListTile(
                key: const ValueKey('use-hours-switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.text('Take orders only during set hours')),
                subtitle: Text(
                  l10n.text(
                    _useHours
                        ? 'Saudi time. Checkout stops taking orders outside these hours.'
                        : 'Off: this branch takes orders at any time.',
                  ),
                ),
                value: _useHours,
                onChanged: (value) => setState(() => _useHours = value),
              ),
              if (_useHours)
                for (final day in saudiWeekOrder)
                  _DayRow(
                    day: day,
                    hours: _days[day],
                    onOpenChanged: (open) => setState(() {
                      _days[day] = open ? _lastHours[day] : null;
                    }),
                    onPickOpen: () => _pick(day, opening: true),
                    onPickClose: () => _pick(day, opening: false),
                    onCopyToAll: () => _copyToAll(day),
                  ),
              if (_useHours) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.text(
                    'A closing time after midnight, such as 3:00 AM, counts for the night of that day. The same opening and closing time means open 24 hours.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.text('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            BranchHoursChoice(
              weeklyHours: _useHours
                  ? WeeklyHours({
                      for (final entry in _days.entries)
                        if (entry.value != null) entry.key: entry.value!,
                    })
                  : null,
              ordersPaused: _paused,
            ),
          ),
          child: Text(l10n.text('Save')),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.hours,
    required this.onOpenChanged,
    required this.onPickOpen,
    required this.onPickClose,
    required this.onCopyToAll,
  });

  final String day;
  final DayHours? hours;
  final ValueChanged<bool> onOpenChanged;
  final VoidCallback onPickOpen;
  final VoidCallback onPickClose;
  final VoidCallback onCopyToAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = l10n.isArabic;
    final theme = Theme.of(context);
    final hours = this.hours;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  weekdayName(day, arabic: arabic),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                l10n.text(hours == null ? 'Closed' : 'Open'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: hours == null ? AppColors.textMuted : null,
                ),
              ),
              Switch(
                key: ValueKey('day-open-$day'),
                value: hours != null,
                onChanged: onOpenChanged,
              ),
            ],
          ),
          if (hours != null)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  key: ValueKey('day-open-time-$day'),
                  onPressed: onPickOpen,
                  child: Text(
                    '${l10n.text('From')} ${hours.open.label(arabic: arabic)}',
                  ),
                ),
                OutlinedButton(
                  key: ValueKey('day-close-time-$day'),
                  onPressed: onPickClose,
                  child: Text(
                    '${l10n.text('To')} ${hours.close.label(arabic: arabic)}',
                  ),
                ),
                TextButton(
                  onPressed: onCopyToAll,
                  child: Text(l10n.text('Use for every day')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Admin > Branches: the line under a branch that shows whether it takes
/// orders now and opens [BranchHoursDialog].
class BranchOrderingHoursTile extends StatelessWidget {
  const BranchOrderingHoursTile({
    super.key,
    required this.branch,
    required this.onTap,
  });

  /// A row of the `branches` table.
  final Map<String, dynamic> branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hours = WeeklyHours.fromJson(branch['weekly_hours']);
    final paused = branch['orders_paused'] == true;
    final now = appNow();
    final String state;
    final Color color;
    if (paused) {
      state = l10n.text('Orders paused');
      color = Theme.of(context).colorScheme.error;
    } else if (hours == null) {
      state = l10n.text('Takes orders at any time');
      color = AppColors.textMuted;
    } else if (hours.isOpenAt(now)) {
      state = l10n.text('Open now');
      color = AppColors.success;
    } else {
      state = l10n.text('Closed now');
      color = AppColors.warning;
    }
    return ListTile(
      key: ValueKey('ordering-hours-${branch['id']}'),
      dense: true,
      leading: const Icon(Icons.schedule_rounded),
      title: Text(l10n.text('Ordering hours')),
      subtitle: Text(
        state,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
      trailing: Icon(
        l10n.isArabic
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
      ),
      onTap: onTap,
    );
  }
}
