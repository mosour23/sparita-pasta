import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'printer_transport.dart';

bool get networkPrintingSupported => true;

Future<void> sendToNetworkPrinter(
  String host,
  int port,
  Uint8List bytes, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  Socket? socket;
  try {
    socket = await Socket.connect(host, port, timeout: timeout);
    socket.add(bytes);
    await socket.flush().timeout(timeout);
    await socket.close().timeout(timeout);
  } on SocketException {
    throw const PrinterException(printerUnreachableMessage);
  } on TimeoutException {
    throw const PrinterException(printerUnreachableMessage);
  } finally {
    socket?.destroy();
  }
}
