import 'dart:typed_data';

import 'printer_transport_stub.dart'
    if (dart.library.io) 'printer_transport_io.dart'
    as impl;

/// Why a ticket could not reach the printer. [message] is English text that
/// has an Arabic translation in `app_localizations.dart`.
class PrinterException implements Exception {
  const PrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}

const printerUnsupportedMessage =
    'Printing works from the app on an Android or iPhone device, not from the web version.';
const printerUnreachableMessage =
    'The printer did not answer. Check that it is on, has paper, and is on the same WiFi as this device, and that the IP address is right.';

/// Sends bytes to a network (WiFi or Ethernet) printer, usually on port
/// 9100. Throws [PrinterException] when the printer can't be reached.
typedef PrinterTransport =
    Future<void> Function(
      String host,
      int port,
      Uint8List bytes, {
      Duration timeout,
    });

/// True where the app can open a network connection to a printer. The web
/// version can't, because browsers don't allow it.
bool get networkPrintingSupported => impl.networkPrintingSupported;

Future<void> sendToNetworkPrinter(
  String host,
  int port,
  Uint8List bytes, {
  Duration timeout = const Duration(seconds: 6),
}) => impl.sendToNetworkPrinter(host, port, bytes, timeout: timeout);
