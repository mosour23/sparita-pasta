import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'kitchen_ticket.dart';

/// Common paper widths for thermal receipt printers, in printer dots
/// (203 dpi). 80 mm paper prints 576 dots across, 58 mm paper prints 384.
const int paper80mmDots = 576;
const int paper58mmDots = 384;

/// A black and white picture ready for the printer. Each row is packed into
/// bytes, 8 dots per byte, leftmost dot in the highest bit, 1 = black.
class TicketRaster {
  const TicketRaster({
    required this.width,
    required this.height,
    required this.bits,
  });

  final int width;
  final int height;
  final Uint8List bits;

  int get bytesPerRow => (width + 7) >> 3;

  bool isBlack(int x, int y) =>
      (bits[y * bytesPerRow + (x >> 3)] & (0x80 >> (x & 7))) != 0;
}

/// Turns RGBA pixels (as from `ui.Image.toByteData`) into a [TicketRaster].
/// Dark and partly dark pixels print black, so thin Arabic strokes stay
/// readable.
TicketRaster rasterFromRgba(
  Uint8List rgba,
  int width,
  int height, {
  int threshold = 160,
}) {
  final bytesPerRow = (width + 7) >> 3;
  final bits = Uint8List(bytesPerRow * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final alpha = rgba[i + 3];
      // Blend with white paper, then measure brightness.
      int onWhite(int channel) => 255 - ((255 - channel) * alpha ~/ 255);
      final luminance =
          (onWhite(rgba[i]) * 299 +
              onWhite(rgba[i + 1]) * 587 +
              onWhite(rgba[i + 2]) * 114) ~/
          1000;
      if (luminance < threshold) {
        bits[y * bytesPerRow + (x >> 3)] |= 0x80 >> (x & 7);
      }
    }
  }
  return TicketRaster(width: width, height: height, bits: bits);
}

/// Draws the ticket as a picture and returns it ready for the printer.
/// [fontFamily] defaults to the device's own font, which on Android and
/// iPhone includes Arabic letters.
///
/// Everything is printed as a picture, not as printer text, because most
/// thermal printers have no Arabic letters built in. The phone or tablet
/// draws the Arabic correctly (joined letters, right to left) and the printer
/// only prints dots.
Future<TicketRaster> renderKitchenTicket(
  KitchenTicket ticket, {
  int widthDots = paper80mmDots,
  String? fontFamily,
}) async {
  final layout = _TicketLayout(ticket, widthDots, fontFamily);
  final height = layout.height;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, widthDots.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  layout.paint(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(widthDots, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  layout.dispose();
  return rasterFromRgba(data!.buffer.asUint8List(), widthDots, height);
}

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);

abstract class _Block {
  double get height;
  void paint(Canvas canvas, double top);
  void dispose() {}
}

class _Gap extends _Block {
  _Gap(this.height);
  @override
  final double height;
  @override
  void paint(Canvas canvas, double top) {}
}

class _Divider extends _Block {
  _Divider(this.left, this.right, this.scale);
  final double left;
  final double right;
  final double scale;

  @override
  double get height => 22 * scale;

  @override
  void paint(Canvas canvas, double top) {
    final paint = Paint()
      ..color = _black
      ..strokeWidth = 2 * scale;
    final y = top + height / 2;
    final dash = 10 * scale;
    for (var x = left; x < right; x += dash * 1.6) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + dash).clamp(left, right), y),
        paint,
      );
    }
  }
}

class _Text extends _Block {
  _Text({
    required String text,
    required double fontSize,
    required TextDirection direction,
    required this.left,
    required double width,
    String? fontFamily,
    bool bold = false,
    TextAlign align = TextAlign.start,
    this.inverted = false,
    this.padding = 0,
  }) : _painter = TextPainter(
         text: TextSpan(
           text: text,
           style: TextStyle(
             color: inverted ? _white : _black,
             fontFamily: fontFamily,
             fontSize: fontSize,
             fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
             height: 1.25,
           ),
         ),
         textAlign: align,
         textDirection: direction,
       )..layout(minWidth: width, maxWidth: width),
       _width = width;

  final TextPainter _painter;
  final double left;
  final double _width;
  final bool inverted;
  final double padding;

  @override
  double get height => _painter.height + padding * 2;

  @override
  void paint(Canvas canvas, double top) {
    if (inverted) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, _width, height),
          const Radius.circular(6),
        ),
        Paint()..color = _black,
      );
    }
    _painter.paint(canvas, Offset(left, top + padding));
  }

  @override
  void dispose() => _painter.dispose();
}

class _TicketLayout {
  _TicketLayout(this.ticket, this.widthDots, this.fontFamily)
    : scale = widthDots / paper80mmDots,
      direction = ticket.arabic ? TextDirection.rtl : TextDirection.ltr {
    _build();
  }

  final KitchenTicket ticket;
  final int widthDots;
  final String? fontFamily;
  final double scale;
  final TextDirection direction;
  final List<_Block> _blocks = [];

  double get _margin => 12 * scale;
  double get _contentWidth => widthDots - _margin * 2;

  int get height {
    final total = _blocks.fold<double>(0, (sum, block) => sum + block.height);
    return (total + 40 * scale).ceil();
  }

  void _text(
    String text, {
    double size = 26,
    bool bold = false,
    TextAlign align = TextAlign.start,
    bool inverted = false,
    double indent = 0,
  }) {
    if (text.trim().isEmpty) return;
    final indentDots = indent * scale;
    final width = _contentWidth - indentDots;
    // An indent sits at the start of the line: the left in English, the
    // right in Arabic.
    final left = direction == TextDirection.ltr
        ? _margin + indentDots
        : _margin;
    _blocks.add(
      _Text(
        text: text,
        fontSize: size * scale,
        direction: direction,
        left: left,
        width: width,
        fontFamily: fontFamily,
        bold: bold,
        align: align,
        inverted: inverted,
        padding: inverted ? 6 * scale : 0,
      ),
    );
  }

  void _gap(double dots) => _blocks.add(_Gap(dots * scale));

  void _divider() => _blocks.add(_Divider(_margin, widthDots - _margin, scale));

  /// "Label: value" on one line, skipped when the value is empty.
  void _field(String label, String value, {bool bold = false}) {
    if (value.trim().isEmpty) return;
    _text('${ticket.label(label)}: $value', bold: bold);
  }

  void _build() {
    _gap(8);
    if (ticket.isReprint) {
      _text(
        ticket.label('REPRINT'),
        size: 28,
        bold: true,
        align: TextAlign.center,
      );
      _gap(4);
    }
    _text(ticket.label('Kitchen ticket'), size: 24, align: TextAlign.center);
    _text(
      '${ticket.label('Order #')} ${ticket.orderNumber}',
      size: 40,
      bold: true,
      align: TextAlign.center,
    );
    // Keep the date in its written order inside Arabic text.
    _text(
      ticket.arabic ? '\u2066${ticket.dateText}\u2069' : ticket.dateText,
      size: 24,
      align: TextAlign.center,
    );
    _gap(8);
    _text(
      ticket.orderTypeBanner,
      size: 44,
      bold: true,
      align: TextAlign.center,
      inverted: true,
    );
    _gap(8);
    _field('Branch', ticket.branchName);
    _field('Customer', ticket.customerName);
    if (ticket.orderType == 'Delivery' || ticket.orderType == 'Car Pickup') {
      _field('Phone', ticket.customerPhone);
    }
    _field('Car', ticket.carDetails, bold: true);
    _field('Address', ticket.address);
    _divider();
    for (final line in ticket.lines) {
      _text('${line.quantity} × ${line.name}', size: 32, bold: true);
      if (line.options.isNotEmpty) {
        _text('+ ${line.options}', size: 26, indent: 28);
      }
      if (line.instructions.isNotEmpty) {
        _text('! ${line.instructions}', size: 28, bold: true, indent: 28);
      }
      _gap(6);
    }
    _divider();
    if (ticket.orderNotes.isNotEmpty) {
      _text(ticket.label('Order notes'), size: 26, bold: true);
      _text(ticket.orderNotes, size: 28, bold: true);
      _divider();
    }
    _field('Dishes', '${ticket.dishCount}');
    _field('Payment', ticket.paymentText);
    _field('Total', ticket.totalText);
    if (ticket.isTest) {
      _gap(8);
      _text(
        ticket.label('TEST PRINT: the printer is working'),
        size: 26,
        bold: true,
        align: TextAlign.center,
      );
    }
  }

  void paint(Canvas canvas) {
    var top = 0.0;
    for (final block in _blocks) {
      block.paint(canvas, top);
      top += block.height;
    }
  }

  void dispose() {
    for (final block in _blocks) {
      block.dispose();
    }
  }
}
