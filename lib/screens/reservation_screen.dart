import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/reservation.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class ReservationScreen extends StatefulWidget {
  const ReservationScreen({super.key});

  @override
  State<ReservationScreen> createState() => _ReservationScreenState();
}

class _ReservationScreenState extends State<ReservationScreen> {
  // Default to 7 PM today, or tomorrow when that slot is too close.
  DateTime _date = _defaultReservationDate(DateTime.now());
  TimeOfDay _time = const TimeOfDay(hour: 19, minute: 0);
  int _guests = 2;
  bool _familySection = false;
  bool _saving = false;

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (selected != null) setState(() => _date = selected);
  }

  Future<void> _chooseTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: context.l10n.text('Choose a reservation time'),
    );
    if (selected != null) setState(() => _time = selected);
  }

  DateTime get _selectedDateTime =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _confirmReservation() async {
    final l10n = context.l10n;
    final now = DateTime.now();
    if (_selectedDateTime.isBefore(now)) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l10n.text('That time has already passed. Choose a later time.'),
            ),
          ),
        );
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    final reservation = Reservation(
      id: 'reservation_${now.microsecondsSinceEpoch}',
      date: DateUtils.dateOnly(_date),
      time:
          '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
      guests: _guests,
      isFamilySection: _familySection,
    );
    await AdminRepository.demo().saveLocalReservation(reservation);
    if (!mounted) return;
    setState(() => _saving = false);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_rounded,
            color: AppColors.success,
            size: 32,
          ),
        ),
        title: Text(l10n.text('Reservation saved')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_dateLabel(_date, l10n.isArabic)} · ${_timeLabel(_time, l10n.isArabic)}',
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              [
                l10n.guestCount(_guests),
                if (_familySection) l10n.text('Family Section'),
              ].join(' · '),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.text(
                'This demo reservation is available in Admin > Reservations for this session.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.text('Continue')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool arabic = l10n.isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('Reserve a Table'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.section,
            ),
            children: [
              Text(
                l10n.text('Make it a special occasion'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.text(
                  'Choose a date, time, and the space that suits your group.',
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              _ReservationSectionCard(
                title: l10n.text('Date and time'),
                icon: Icons.calendar_month_rounded,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final dateTile = _PickerTile(
                      label: l10n.text('Date'),
                      value: _dateLabel(_date, arabic),
                      icon: Icons.calendar_today_rounded,
                      onTap: _chooseDate,
                    );
                    final timeTile = _PickerTile(
                      label: l10n.text('Time'),
                      value: _timeLabel(_time, arabic),
                      icon: Icons.schedule_rounded,
                      onTap: _chooseTime,
                    );
                    if (constraints.maxWidth < 440) {
                      return Column(
                        children: [
                          dateTile,
                          const SizedBox(height: 10),
                          timeTile,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: dateTile),
                        const SizedBox(width: 12),
                        Expanded(child: timeTile),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              _ReservationSectionCard(
                title: l10n.text('Your party'),
                icon: Icons.groups_rounded,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.text('Number of guests'),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                l10n.text('Select up to 12 guests'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: l10n.text('Remove one guest'),
                          onPressed: _guests > 1
                              ? () => setState(() => _guests--)
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        SizedBox(
                          width: 42,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              '$_guests',
                              key: ValueKey(_guests),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: l10n.text('Add one guest'),
                          onPressed: _guests < 12
                              ? () => setState(() => _guests++)
                              : null,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _familySection,
                      onChanged: (value) =>
                          setState(() => _familySection = value),
                      title: Text(
                        l10n.text('Family Section (Privacy)'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        l10n.text(
                          'Request a family section for added privacy.',
                        ),
                      ),
                      secondary: const Icon(
                        Icons.family_restroom_rounded,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.text(
                          'Demo booking: your request is saved in this app session and can be reviewed by the admin.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _confirmReservation,
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.event_available_rounded),
                    label: Text(
                      l10n.text(
                        _saving ? 'Saving reservation…' : 'Confirm Reservation',
                      ),
                    ),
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

class _ReservationSectionCard extends StatelessWidget {
  const _ReservationSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surfaceMuted,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 3),
                  Text(value, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
            const Icon(Icons.expand_more_rounded),
          ],
        ),
      ),
    ),
  );
}

const List<String> _englishMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _arabicMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String _dateLabel(DateTime value, [bool arabic = false]) => arabic
    ? '${value.day} ${_arabicMonths[value.month - 1]} ${value.year}'
    : '${_englishMonths[value.month - 1]} ${value.day}, ${value.year}';

String _timeLabel(TimeOfDay time, [bool arabic = false]) {
  final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  final minute = time.minute.toString().padLeft(2, '0');
  final bool am = time.period == DayPeriod.am;
  final String period = arabic ? (am ? 'ص' : 'م') : (am ? 'AM' : 'PM');
  return '$hour:$minute $period';
}

DateTime _defaultReservationDate(DateTime now) {
  final DateTime today = DateUtils.dateOnly(now);
  final DateTime tonight = today.add(const Duration(hours: 19));
  return tonight.isBefore(now.add(const Duration(minutes: 30)))
      ? today.add(const Duration(days: 1))
      : today;
}
