import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../data/admin_repository.dart';
import '../models/reservation.dart';

class ReservationScreen extends StatefulWidget {
  const ReservationScreen({super.key});

  @override
  State<ReservationScreen> createState() => _ReservationScreenState();
}

class _ReservationScreenState extends State<ReservationScreen> {
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  TimeOfDay _selectedTime = const TimeOfDay(hour: 19, minute: 0);
  int _guestCount = 2;
  bool _familySection = false;

  String _formatDate(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatMediumDate(date);

  String _formatTime(BuildContext context, TimeOfDay time) =>
      MaterialLocalizations.of(context).formatTimeOfDay(time);

  Future<void> _chooseDate() async {
    final l10n = context.l10n;
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: l10n.text('SELECT RESERVATION DATE'),
      cancelText: l10n.text('Cancel'),
      confirmText: l10n.text('Select'),
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedDate = selected);
  }

  Future<void> _chooseTime() async {
    final l10n = context.l10n;
    final selected = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      helpText: l10n.text('SELECT RESERVATION TIME'),
      cancelText: l10n.text('Cancel'),
      confirmText: l10n.text('Select'),
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedTime = selected);
  }

  Future<void> _confirmReservation() async {
    final l10n = context.l10n;
    final createdAt = DateTime.now();
    final reservation = Reservation(
      id: 'demo_res_${createdAt.microsecondsSinceEpoch}',
      date: _selectedDate,
      time: _formatTime(context, _selectedTime),
      guests: _guestCount,
      isFamilySection: _familySection,
    );

    try {
      await AdminRepository.demo().saveLocalReservation(reservation);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.text(
              'Unable to save this demo reservation. Please try again.',
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;

    final familyStatus = l10n.text(
      _familySection ? 'Requested' : 'Not requested',
    );
    final reservationSavedMessage = l10n.isArabic
        ? 'التاريخ: ${_formatDate(context, _selectedDate)}\n'
              'الوقت: ${_formatTime(context, _selectedTime)}\n'
              'عدد الضيوف: $_guestCount\n'
              'قسم العائلات (خصوصية): $familyStatus'
        : 'Date: ${_formatDate(context, _selectedDate)}\n'
              'Time: ${_formatTime(context, _selectedTime)}\n'
              'Number of Guests: $_guestCount\n'
              'Family Section (Privacy): $familyStatus';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.event_available_rounded,
          color: AppColors.primary,
          size: 42,
        ),
        title: Text(l10n.text('Reservation saved')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reservationSavedMessage),
            const SizedBox(height: 16),
            Text(
              l10n.text(
                'Saved to Admin > Reservations for this app session. This demo request has not been sent to the restaurant.',
              ),
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.text('Done')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(context.l10n.text('Reserve a Table'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Card(
                  color: AppColors.secondary,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.event_available_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.text('Plan your visit'),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.l10n.text(
                                  'Choose a date, time, and party size.',
                                ),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  context.l10n.text('Reservation Details'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1AC73424),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(context.l10n.text('Date')),
                    subtitle: Text(_formatDate(context, _selectedDate)),
                    trailing: TextButton(
                      onPressed: _chooseDate,
                      child: Text(context.l10n.text('Change')),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1AC73424),
                      child: Icon(
                        Icons.schedule_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(context.l10n.text('Time')),
                    subtitle: Text(_formatTime(context, _selectedTime)),
                    trailing: TextButton(
                      onPressed: _chooseTime,
                      child: Text(context.l10n.text('Change')),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  context.l10n.text('Number of Guests'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: context.l10n.text('Remove one guest'),
                          onPressed: _guestCount <= 1
                              ? null
                              : () => setState(() => _guestCount--),
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(width: 16),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(scale: animation, child: child),
                          child: Text(
                            '$_guestCount',
                            key: ValueKey(_guestCount),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.l10n.text(
                            _guestCount == 1 ? 'guest' : 'guests',
                          ),
                        ),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: context.l10n.text('Add one guest'),
                          onPressed: _guestCount >= 12
                              ? null
                              : () => setState(() => _guestCount++),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Card(
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    secondary: const CircleAvatar(
                      backgroundColor: Color(0x1AC73424),
                      child: Icon(
                        Icons.family_restroom_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(context.l10n.text('Family Section (Privacy)')),
                    subtitle: Text(
                      context.l10n.text(
                        'Request seating in the private family section.',
                      ),
                    ),
                    value: _familySection,
                    onChanged: (value) =>
                        setState(() => _familySection = value),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _confirmReservation,
                  icon: const Icon(Icons.event_available_rounded),
                  label: Text(context.l10n.text('Confirm Reservation')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
