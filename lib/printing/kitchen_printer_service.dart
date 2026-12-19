import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/admin_repository.dart';
import 'escpos.dart';
import 'kitchen_ticket.dart';
import 'printer_transport.dart';
import 'ticket_renderer.dart';

/// The kitchen printer set up on this device. Kept on the device itself
/// (not in the database) because each tablet or phone talks to the printer
/// on its own WiFi.
@immutable
class KitchenPrinterSettings {
  const KitchenPrinterSettings({
    this.host = '',
    this.port = defaultPort,
    this.paperWidthMm = 80,
    this.autoPrint = false,
    this.arabicTickets = false,
  });

  /// Port 9100 is the standard "raw printing" port on network printers.
  static const int defaultPort = 9100;

  /// The printer's IP address on the restaurant WiFi, such as 192.168.1.100.
  final String host;
  final int port;

  /// 80 or 58.
  final int paperWidthMm;

  /// Print every new order by itself while Admin is open on this device.
  final bool autoPrint;

  /// Print ticket labels in Arabic instead of English.
  final bool arabicTickets;

  bool get isConfigured => host.trim().isNotEmpty;

  int get widthDots => paperWidthMm == 58 ? paper58mmDots : paper80mmDots;

  KitchenPrinterSettings copyWith({
    String? host,
    int? port,
    int? paperWidthMm,
    bool? autoPrint,
    bool? arabicTickets,
  }) => KitchenPrinterSettings(
    host: host ?? this.host,
    port: port ?? this.port,
    paperWidthMm: paperWidthMm ?? this.paperWidthMm,
    autoPrint: autoPrint ?? this.autoPrint,
    arabicTickets: arabicTickets ?? this.arabicTickets,
  );

  /// English error text for a bad IP address or port, or null when fine.
  static String? validateHost(String value) {
    final text = value.trim();
    if (text.isEmpty) return 'Enter the printer\'s IP address.';
    final ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');
    final match = ipv4.firstMatch(text);
    if (match != null) {
      final ok = [1, 2, 3, 4].every((i) => int.parse(match.group(i)!) <= 255);
      return ok ? null : 'Check the IP address, for example 192.168.1.100.';
    }
    // A host name such as kitchen-printer.local is fine too.
    final hostName = RegExp(
      r'^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$',
    );
    if (hostName.hasMatch(text) && !RegExp(r'^[\d.]+$').hasMatch(text)) {
      return null;
    }
    return 'Check the IP address, for example 192.168.1.100.';
  }

  static String? validatePort(String value) {
    final port = int.tryParse(value.trim());
    if (port == null || port < 1 || port > 65535) {
      return 'Enter a port from 1 to 65535. Most printers use 9100.';
    }
    return null;
  }
}

typedef TicketRenderer =
    Future<TicketRaster> Function(KitchenTicket ticket, {int widthDots});

/// Prints kitchen tickets on a WiFi (network) thermal printer and remembers
/// which orders already have a ticket, so automatic printing never prints
/// the same order twice.
class KitchenPrinterService extends ChangeNotifier {
  KitchenPrinterService({
    PrinterTransport? transport,
    TicketRenderer? renderer,
    bool? supported,
    Future<SharedPreferences> Function()? preferences,
  }) : _transport = transport ?? sendToNetworkPrinter,
       _renderer = renderer ?? renderKitchenTicket,
       isSupported = supported ?? networkPrintingSupported,
       _preferences = preferences ?? SharedPreferences.getInstance;

  static const _hostKey = 'kitchen_printer.host';
  static const _portKey = 'kitchen_printer.port';
  static const _paperKey = 'kitchen_printer.paper_mm';
  static const _autoKey = 'kitchen_printer.auto_print';
  static const _arabicKey = 'kitchen_printer.arabic';
  static const _printedKey = 'kitchen_printer.printed_order_ids';

  /// How many printed order ids to remember. Far more than a day of orders.
  static const int rememberedOrders = 500;

  final PrinterTransport _transport;
  final TicketRenderer _renderer;
  final Future<SharedPreferences> Function() _preferences;

  /// False on the web version, which can't reach a printer.
  final bool isSupported;

  KitchenPrinterSettings _settings = const KitchenPrinterSettings();
  final LinkedHashSet<String> _printed = LinkedHashSet<String>();
  final Set<String> _printing = {};
  bool _loaded = false;
  bool _checking = false;
  String? _autoPrintError;
  bool _disposed = false;

  KitchenPrinterSettings get settings => _settings;
  bool get isLoaded => _loaded;

  /// English text of the last automatic printing failure, or null.
  String? get autoPrintError => _autoPrintError;

  bool get canAutoPrint =>
      isSupported && _settings.autoPrint && _settings.isConfigured;

  bool isPrinted(String orderId) => _printed.contains(orderId);
  bool isPrinting(String orderId) => _printing.contains(orderId);

  Future<void> load() async {
    try {
      final prefs = await _preferences();
      _settings = KitchenPrinterSettings(
        host: prefs.getString(_hostKey) ?? '',
        port: prefs.getInt(_portKey) ?? KitchenPrinterSettings.defaultPort,
        paperWidthMm: prefs.getInt(_paperKey) ?? 80,
        autoPrint: prefs.getBool(_autoKey) ?? false,
        arabicTickets: prefs.getBool(_arabicKey) ?? false,
      );
      _printed
        ..clear()
        ..addAll(prefs.getStringList(_printedKey) ?? const []);
    } catch (_) {
      // No saved settings on this device (or storage unavailable): start
      // with an empty printer setup.
    }
    _loaded = true;
    _notify();
  }

  Future<void> saveSettings(KitchenPrinterSettings settings) async {
    _settings = settings;
    _autoPrintError = null;
    _notify();
    try {
      final prefs = await _preferences();
      await prefs.setString(_hostKey, settings.host.trim());
      await prefs.setInt(_portKey, settings.port);
      await prefs.setInt(_paperKey, settings.paperWidthMm);
      await prefs.setBool(_autoKey, settings.autoPrint);
      await prefs.setBool(_arabicKey, settings.arabicTickets);
    } catch (_) {
      // Settings still apply until the app closes.
    }
  }

  /// Turns automatic printing on or off. When turning it on, orders that are
  /// already in the list are marked as printed, so only orders that come in
  /// from now on print by themselves.
  Future<void> setAutoPrint(bool on, AdminRepository repository) async {
    if (on) {
      final orders = await repository.orders();
      _markPrinted(orders.map((order) => order['id']?.toString() ?? ''));
      await _savePrinted();
    }
    await saveSettings(_settings.copyWith(autoPrint: on));
  }

  /// Renders and sends one ticket. Throws [PrinterException].
  Future<void> printTicket(KitchenTicket ticket) async {
    if (!isSupported) {
      throw const PrinterException(printerUnsupportedMessage);
    }
    if (!_settings.isConfigured) {
      throw const PrinterException(printerNotSetUpMessage);
    }
    final raster = await _renderer(ticket, widthDots: _settings.widthDots);
    final Uint8List bytes = escPosForRaster(raster);
    await _transport(_settings.host.trim(), _settings.port, bytes);
  }

  Future<void> printTest() =>
      printTicket(KitchenTicket.test(arabic: _settings.arabicTickets));

  /// Prints the ticket for [order]. A second print of the same order is
  /// marked "REPRINT" on the paper. Throws [PrinterException].
  Future<void> printOrder(
    Map<String, dynamic> order,
    AdminRepository repository,
  ) async {
    final id = order['id']?.toString() ?? '';
    if (id.isEmpty || _printing.contains(id)) return;
    _printing.add(id);
    _notify();
    try {
      final items = await repository.ticketOrderItems(id);
      final ticket = KitchenTicket.fromOrder(
        order,
        items,
        arabic: _settings.arabicTickets,
        isReprint: _printed.contains(id),
      );
      await printTicket(ticket);
      _markPrinted([id]);
      await _savePrinted();
    } on PrinterException {
      rethrow;
    } catch (_) {
      throw const PrinterException(printerOrderLoadMessage);
    } finally {
      _printing.remove(id);
      _notify();
    }
  }

  /// Automatic printing: prints every order that has no ticket yet, oldest
  /// first. Stops at the first failure and tries again on the next check.
  /// Returns how many tickets printed.
  Future<int> printNewOrders(AdminRepository repository) async {
    if (!canAutoPrint || _checking) return 0;
    _checking = true;
    var printed = 0;
    try {
      final orders = await repository.orders();
      final waiting = orders
          .where((order) {
            final id = order['id']?.toString() ?? '';
            return id.isNotEmpty &&
                !_printed.contains(id) &&
                order['status'] != 'cancelled';
          })
          .toList()
          .reversed;
      for (final order in waiting) {
        if (_disposed || !canAutoPrint) break;
        await printOrder(order, repository);
        printed++;
      }
      if (_autoPrintError != null) {
        _autoPrintError = null;
        _notify();
      }
    } on PrinterException catch (error) {
      _autoPrintError = error.message;
      _notify();
    } catch (_) {
      _autoPrintError = printerOrderLoadMessage;
      _notify();
    } finally {
      _checking = false;
    }
    return printed;
  }

  void _markPrinted(Iterable<String> ids) {
    for (final id in ids) {
      if (id.isEmpty) continue;
      _printed
        ..remove(id)
        ..add(id);
    }
    while (_printed.length > rememberedOrders) {
      _printed.remove(_printed.first);
    }
  }

  Future<void> _savePrinted() async {
    try {
      final prefs = await _preferences();
      await prefs.setStringList(_printedKey, _printed.toList());
    } catch (_) {
      // Kept in memory until the app closes.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

const printerNotSetUpMessage =
    'Set up the kitchen printer first in Admin > Printer.';
const printerOrderLoadMessage =
    'The order could not be loaded for printing. Check the internet connection and try again.';
