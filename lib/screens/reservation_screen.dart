import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/reservation.dart';
import '../theme/app_colors.dart';

class ReservationScreen extends StatefulWidget {
  const ReservationScreen({super.key});

  @override
  State<ReservationScreen> createState() => _ReservationScreenState();
}

class _ReservationScreenState extends State<ReservationScreen> {
  DateTime _date = DateTime.now();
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
      helpText: context.l10n.text('SELECT A RESERVATION TIME'),
    );
    if (selected != null) setState(() => _time = selected);
  }

  Future<void> _confirmReservation() async {
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    final now = DateTime.now();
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
        title: Text(context.l10n.text('Reservation saved')),
        content: Text(
          context.l10n.text(
            'This demo reservation is available in Admin > Reservations for this session.',
          ),
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.l10n.text('Continue')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.text('Reserve a Table'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                context.l10n.text('Make it a special occasion'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.text(
                  'Choose a date, time, and the space that suits your group.',
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              _ReservationSectionCard(
                title: context.l10n.text('Date and time'),
                icon: Icons.calendar_month_rounded,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final dateTile = _PickerTile(
                      label: context.l10n.text('Date'),
                      value: MaterialLocalizations.of(
                        context,
                      ).formatMediumDate(_date),
                      icon: Icons.calendar_today_rounded,
                      onTap: _chooseDate,
                    );
                    final timeTile = _PickerTile(
                      label: context.l10n.text('Time'),
                      value: MaterialLocalizations.of(
                        context,
                      ).formatTimeOfDay(_time, alwaysUse24HourFormat: false),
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
                title: context.l10n.text('Your party'),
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
                                context.l10n.text('Number of guests'),
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              SizedBox(height: 3),
                              Text(
                                context.l10n.text('Select up to 12 guests'),
                                style: TextStyle(
                                  color: AppColors.secondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: context.l10n.text('Remove one guest'),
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
                          tooltip: context.l10n.text('Add one guest'),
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
                        context.l10n.text('Family Section (Privacy)'),
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        context.l10n.text(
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
              Card(
                color: AppColors.secondary.withValues(alpha: 0.06),
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.secondary,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.l10n.text(
                            'Demo booking: your request is saved in this app session and can be reviewed by the admin.',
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
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.3),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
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
                        context.l10n.text(
                          _saving
                              ? 'Saving reservation…'
                              : 'Confirm Reservation',
                        ),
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
              Text(title, style: Theme.of(context).textTheme.titleMedium),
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
    color: AppColors.background,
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
