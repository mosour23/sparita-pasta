import 'dart:typed_data';

import 'ticket_renderer.dart';

/// ESC/POS commands for a printed picture. ESC/POS is the command language
/// used by almost every thermal receipt printer (Epson, Xprinter, Rongta,
/// Sunmi, HPRT and others).
///
/// Only four standard commands are used:
/// - `ESC @` resets the printer,
/// - `GS v 0` prints a raster picture (sent in bands so small printers with
///   little memory cope),
/// - `ESC d` feeds paper past the cutter,
/// - `GS V` cuts the paper (printers without a cutter ignore it).
Uint8List escPosForRaster(
  TicketRaster raster, {
  bool cut = true,
  int bandHeight = 240,
  int feedLines = 4,
}) {
  final out = BytesBuilder(copy: false);
  out.add(const [0x1B, 0x40]); // ESC @: reset
  final bytesPerRow = raster.bytesPerRow;
  for (var top = 0; top < raster.height; top += bandHeight) {
    final rows = (raster.height - top) < bandHeight
        ? raster.height - top
        : bandHeight;
    out.add([
      0x1D, 0x76, 0x30, 0x00, // GS v 0, normal size
      bytesPerRow & 0xFF,
      (bytesPerRow >> 8) & 0xFF,
      rows & 0xFF,
      (rows >> 8) & 0xFF,
    ]);
    out.add(
      Uint8List.sublistView(
        raster.bits,
        top * bytesPerRow,
        (top + rows) * bytesPerRow,
      ),
    );
  }
  out.add([0x1B, 0x64, feedLines.clamp(0, 255)]); // ESC d n: feed n lines
  if (cut) out.add(const [0x1D, 0x56, 0x42, 0x00]); // GS V 66 0: feed and cut
  return out.toBytes();
}
