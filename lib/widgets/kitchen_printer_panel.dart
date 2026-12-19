import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/admin_repository.dart';
import '../l10n/app_localizations.dart';
import '../printing/kitchen_printer_service.dart';
import '../printing/printer_transport.dart';
import '../theme/app_theme.dart';
import 'section_header.dart';

/// Admin > Printer: connects this device to a WiFi kitchen printer.
class KitchenPrinterPanel extends StatefulWidget {
  const KitchenPrinterPanel({super.key, required this.repository});

  final AdminRepository repository;

  @override
  State<KitchenPrinterPanel> createState() => _KitchenPrinterPanelState();
}

class _KitchenPrinterPanelState extends State<KitchenPrinterPanel> {
  final _formKey = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _port = TextEditingController();
  int _paperWidthMm = 80;
  bool _arabicTickets = false;
  bool _filled = false;
  bool _saving = false;
  bool _testing = false;
  bool _switchingAuto = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = context.watch<KitchenPrinterService>();
    if (!_filled && service.isLoaded) {
      final settings = service.settings;
      _host.text = settings.host;
      _port.text = '${settings.port}';
      _paperWidthMm = settings.paperWidthMm;
      _arabicTickets = settings.arabicTickets;
      _filled = true;
    }
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  KitchenPrinterSettings _formSettings(KitchenPrinterService service) =>
      service.settings.copyWith(
        host: _host.text.trim(),
        port: int.tryParse(_port.text.trim()),
        paperWidthMm: _paperWidthMm,
        arabicTickets: _arabicTickets,
      );

  Future<bool> _save({bool quiet = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return false;
    final service = context.read<KitchenPrinterService>();
    final l10n = context.l10n;
    setState(() => _saving = true);
    await service.saveSettings(_formSettings(service));
    if (!mounted) return true;
    setState(() => _saving = false);
    if (!quiet) {
      _snack(l10n.text('Printer saved on this device.'));
    }
    return true;
  }

  Future<void> _testPrint() async {
    if (!await _save(quiet: true) || !mounted) return;
    final service = context.read<KitchenPrinterService>();
    final l10n = context.l10n;
    setState(() => _testing = true);
    try {
      await service.printTest();
      if (mounted) {
        _snack(l10n.text('Test ticket sent. Check the printer.'));
      }
    } on PrinterException catch (error) {
      if (mounted) _snack(l10n.text(error.message));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _setAutoPrint(bool on) async {
    if (on && !await _save(quiet: true)) return;
    if (!mounted) return;
    final service = context.read<KitchenPrinterService>();
    final l10n = context.l10n;
    setState(() => _switchingAuto = true);
    try {
      await service.setAutoPrint(on, widget.repository);
    } catch (_) {
      if (mounted) {
        _snack(l10n.text(printerOrderLoadMessage));
      }
    } finally {
      if (mounted) setState(() => _switchingAuto = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final service = context.watch<KitchenPrinterService>();
    final textTheme = Theme.of(context).textTheme;
    if (!service.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!service.isSupported) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: StatusMessage(
            icon: Icons.print_disabled_outlined,
            title: l10n.text('Printing needs the phone or tablet app'),
            message: l10n.text(printerUnsupportedMessage),
          ),
        ),
      );
    }
    final busy = _saving || _testing || _switchingAuto;
    return Form(
      key: _formKey,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(l10n.text('Kitchen printer'), style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.text(
                  'Order tickets print on a WiFi receipt printer in the kitchen. Set this up on the tablet or phone that stays in the restaurant, on the same WiFi as the printer.',
                ),
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _host,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.text('Printer IP address'),
                  hintText: '192.168.1.100',
                  helperText: l10n.text(
                    'Print the printer\'s self-test page to find it.',
                  ),
                  helperMaxLines: 3,
                  prefixIcon: const Icon(Icons.lan_outlined),
                ),
                validator: (value) {
                  final error = KitchenPrinterSettings.validateHost(
                    value ?? '',
                  );
                  return error == null ? null : l10n.text(error);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _port,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: l10n.text('Port'),
                  helperText: l10n.text('Most printers use 9100.'),
                  prefixIcon: const Icon(Icons.settings_ethernet_rounded),
                ),
                validator: (value) {
                  final error = KitchenPrinterSettings.validatePort(
                    value ?? '',
                  );
                  return error == null ? null : l10n.text(error);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.text('Paper width'), style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 80,
                    label: Text(l10n.text('80 mm (most common)')),
                  ),
                  ButtonSegment(value: 58, label: Text(l10n.text('58 mm'))),
                ],
                selected: {_paperWidthMm},
                onSelectionChanged: busy
                    ? null
                    : (value) => setState(() => _paperWidthMm = value.first),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.text('Ticket language'), style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(l10n.text('English')),
                  ),
                  ButtonSegment(value: true, label: Text(l10n.text('Arabic'))),
                ],
                selected: {_arabicTickets},
                onSelectionChanged: busy
                    ? null
                    : (value) => setState(() => _arabicTickets = value.first),
              ),
              const SizedBox(height: AppSpacing.xl),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => _save(),
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(l10n.text('Save printer')),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _testPrint,
                    icon: _testing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print_outlined),
                    label: Text(l10n.text('Print test ticket')),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: service.settings.autoPrint,
                onChanged: busy ? null : _setAutoPrint,
                title: Text(l10n.text('Print new orders automatically')),
                subtitle: Text(
                  l10n.text(
                    'Works while Admin is open on this device. Orders already in the list are not printed. When this is off, staff tap Print ticket in Orders.',
                  ),
                ),
              ),
              if (service.autoPrintError != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    l10n.text(service.autoPrintError!),
                    style: textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.text('Which printer to buy'),
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.text(
                  'Any 80 mm thermal receipt printer with WiFi or a network (LAN) port that supports ESC/POS works, for example Epson TM-T20 or TM-T82 or an Xprinter. Give it a fixed IP address on the router so it does not change.',
                ),
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prints each new order by itself while Admin is open, when the owner has
/// switched on automatic printing for this device.
class KitchenAutoPrintWatcher extends StatefulWidget {
  const KitchenAutoPrintWatcher({
    super.key,
    required this.repository,
    required this.child,
    this.interval = const Duration(seconds: 15),
  });

  final AdminRepository repository;
  final Widget child;
  final Duration interval;

  @override
  State<KitchenAutoPrintWatcher> createState() =>
      _KitchenAutoPrintWatcherState();
}

class _KitchenAutoPrintWatcherState extends State<KitchenAutoPrintWatcher> {
  Timer? _timer;
  KitchenPrinterService? _service;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = context.read<KitchenPrinterService>();
    if (!identical(service, _service)) {
      _service?.removeListener(_update);
      _service = service..addListener(_update);
      _update();
    }
  }

  void _update() {
    final on = _service?.canAutoPrint ?? false;
    if (on && _timer == null) {
      _timer = Timer.periodic(widget.interval, (_) => _check());
      unawaited(_check());
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  Future<void> _check() async {
    await _service?.printNewOrders(widget.repository);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _service?.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A bar under the admin tabs when automatic printing has stopped working,
/// so staff notice before tickets go missing.
class KitchenPrinterAlert extends StatelessWidget {
  const KitchenPrinterAlert({super.key, required this.repository});

  final AdminRepository repository;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<KitchenPrinterService>();
    final error = service.autoPrintError;
    if (!service.canAutoPrint || error == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(Icons.print_disabled_outlined, color: scheme.onErrorContainer),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                '${l10n.text('Kitchen tickets are not printing.')} ${l10n.text(error)}',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
            TextButton(
              onPressed: () => service.printNewOrders(repository),
              child: Text(l10n.text('Try again')),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Print ticket" in Admin > Orders. Says "Print again" once the order has
/// a ticket; the paper then says REPRINT.
class KitchenPrintButton extends StatelessWidget {
  const KitchenPrintButton({
    super.key,
    required this.order,
    required this.repository,
  });

  final Map<String, dynamic> order;
  final AdminRepository repository;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<KitchenPrinterService>();
    if (!service.isSupported) return const SizedBox.shrink();
    final l10n = context.l10n;
    final id = order['id']?.toString() ?? '';
    final printing = service.isPrinting(id);
    final printed = service.isPrinted(id);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: printing
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await service.printOrder(order, repository);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(l10n.text('Ticket sent to the printer.')),
                      ),
                    );
                  } on PrinterException catch (error) {
                    messenger.showSnackBar(
                      SnackBar(content: Text(l10n.text(error.message))),
                    );
                  }
                },
          icon: printing
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(printed ? Icons.replay_rounded : Icons.print_outlined),
          label: Text(l10n.text(printed ? 'Print again' : 'Print ticket')),
        ),
      ),
    );
  }
}
