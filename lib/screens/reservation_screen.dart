import 'package:flutter/material.dart';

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

  static const List<String> _monthNames = [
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

  String _formatDate(DateTime date) =>
      '${_monthNames[date.month - 1]} ${date.day}, ${date.year}';

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      locale: const Locale('en', 'US'),
      helpText: 'SELECT RESERVATION DATE',
      cancelText: 'Cancel',
      confirmText: 'Select',
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedDate = selected);
  }

  Future<void> _chooseTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      helpText: 'SELECT RESERVATION TIME',
      cancelText: 'Cancel',
      confirmText: 'Select',
      builder: (context, child) => Localizations.override(
        context: context,
        locale: const Locale('en', 'US'),
        child: child,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedTime = selected);
  }

  Future<void> _confirmReservation() async {
    final createdAt = DateTime.now();
    final reservation = Reservation(
      id: 'demo_res_${createdAt.microsecondsSinceEpoch}',
      date: _selectedDate,
      time: _formatTime(_selectedTime),
      guests: _guestCount,
      isFamilySection: _familySection,
    );

    try {
      await AdminRepository.demo().saveLocalReservation(reservation);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Unable to save this demo reservation. Please try again.'),
        ),
      );
      return;
    }
    if (!mounted) return;

    final familyStatus = _familySection ? 'Requested' : 'Not requested';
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
        title: const Text('Reservation saved'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Date: ${_formatDate(_selectedDate)}'),
            const SizedBox(height: 6),
            Text('Time: ${_formatTime(_selectedTime)}'),
            const SizedBox(height: 6),
            Text('Number of Guests: $_guestCount'),
            const SizedBox(height: 6),
            Text('Family Section (Privacy): $familyStatus'),
            const SizedBox(height: 16),
            Text(
              'Saved to Admin > Reservations for this app session. '
              'This demo request has not been sent to the restaurant.',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Reserve a Table')),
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
                                'Plan your visit',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Choose a date, time, and party size.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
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
                  'Reservation Details',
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
                    title: const Text('Date'),
                    subtitle: Text(_formatDate(_selectedDate)),
                    trailing: TextButton(
                      onPressed: _chooseDate,
                      child: const Text('Change'),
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
                    title: const Text('Time'),
                    subtitle: Text(_formatTime(_selectedTime)),
                    trailing: TextButton(
                      onPressed: _chooseTime,
                      child: const Text('Change'),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Number of Guests',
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
                          tooltip: 'Remove one guest',
                          onPressed: _guestCount <= 1
                              ? null
                              : () => setState(() => _guestCount--),
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          '$_guestCount',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(width: 8),
                        Text(_guestCount == 1 ? 'guest' : 'guests'),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: 'Add one guest',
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
                    title: const Text('Family Section (Privacy)'),
                    subtitle: const Text(
                      'Request seating in the private family section.',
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
                  label: const Text('Confirm Reservation'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
