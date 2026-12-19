import 'dart:typed_data';

import 'printer_transport.dart';

bool get networkPrintingSupported => false;

Future<void> sendToNetworkPrinter(
  String host,
  int port,
  Uint8List bytes, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  throw const PrinterException(printerUnsupportedMessage);
}
