import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'escpos.dart';

/// One printed row. [right] is drawn right-aligned on the same row.
class PLine {
  const PLine(this.left, {this.right = '', this.size = 24, this.bold = false, this.center = false})
      : divider = false;
  const PLine.div()
      : left = '',
        right = '',
        size = 0,
        bold = false,
        center = false,
        divider = true;

  final String left;
  final String right;
  final double size;
  final bool bold;
  final bool center;
  final bool divider;
}

/// Prints by drawing text to an image, so Myanmar text prints correctly on
/// any ESC/POS printer (printer fonts cannot shape Myanmar script).
class PrintService {
  static const _black = Color(0xFF000000);
  static const _fonts = ['Myanmar Text', 'Noto Sans Myanmar', 'Padauk', 'Pyidaungsu'];

  Future<void> send(String target, List<PLine> lines, {int paperMm = 80, bool openDrawer = false}) async {
    final t = parseTarget(target);
    final width = paperMm == 58 ? 384 : 576;
    final bmp = await render(lines, width);
    final bytes = escposRaster(bmp, openDrawer: openDrawer);
    final sock = await Socket.connect(t.host, t.port, timeout: const Duration(seconds: 4));
    try {
      sock.add(bytes);
      await sock.flush();
    } finally {
      await sock.close();
    }
  }

  TextPainter _tp(String text, PLine l, {TextAlign align = TextAlign.left}) => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: _black,
            fontSize: l.size,
            height: 1.35,
            fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
            fontFamilyFallback: _fonts,
          ),
        ),
        textAlign: align,
        textDirection: TextDirection.ltr,
      );

  Future<Bitmap> render(List<PLine> lines, int width) async {
    const pad = 10.0;
    final inner = width - pad * 2;
    final rows = <({TextPainter? l, TextPainter? r, double h, bool div})>[];
    var total = pad;
    for (final line in lines) {
      if (line.divider) {
        rows.add((l: null, r: null, h: 18.0, div: true));
        total += 18.0;
        continue;
      }
      TextPainter? right;
      var maxLeft = inner;
      if (line.right.isNotEmpty) {
        right = _tp(line.right, line)..layout(maxWidth: inner);
        maxLeft = math.max(40.0, inner - right.width - 16);
      }
      final left = _tp(line.left, line, align: line.center ? TextAlign.center : TextAlign.left)
        ..layout(minWidth: line.center ? maxLeft : 0, maxWidth: maxLeft);
      final h = math.max(left.height, right?.height ?? 0.0) + 2.0;
      rows.add((l: left, r: right, h: h, div: false));
      total += h;
    }
    total += pad;
    final height = total.ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = const Color(0xFFFFFFFF));
    final dash = Paint()
      ..color = _black
      ..strokeWidth = 2;
    var y = pad;
    for (final r in rows) {
      if (r.div) {
        for (var x = pad; x < width - pad; x += 12) {
          canvas.drawLine(Offset(x, y + 9), Offset(math.min(x + 6, width - pad), y + 9), dash);
        }
      } else {
        r.l!.paint(canvas, Offset(pad, y));
        if (r.r != null) r.r!.paint(canvas, Offset(width - pad - r.r!.width, y));
      }
      y += r.h;
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    picture.dispose();
    if (data == null) throw StateError('Could not draw the receipt');
    return toBitmap(data.buffer.asUint8List(), width, height);
  }
}
