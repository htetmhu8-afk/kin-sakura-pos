import 'dart:typed_data';

import 'package:cafe_pos/print/escpos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toBitmap: dark pixels become set bits', () {
    // 9x1 image: first and last pixel black, others white.
    final rgba = Uint8List(9 * 4);
    for (var x = 0; x < 9; x++) {
      final v = (x == 0 || x == 8) ? 0 : 255;
      rgba.setAll(x * 4, [v, v, v, 255]);
    }
    final b = toBitmap(rgba, 9, 1);
    expect(b.widthBytes, 2);
    expect(b.bits[0], 0x80);
    expect(b.bits[1], 0x80);
  });

  test('raster command is split into bands and ends with a cut', () {
    final bmp = Bitmap(16, 300, Uint8List(2 * 300));
    final bytes = escposRaster(bmp, band: 128, openDrawer: true);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    var bands = 0;
    for (var i = 0; i < bytes.length - 3; i++) {
      if (bytes[i] == 0x1D && bytes[i + 1] == 0x76 && bytes[i + 2] == 0x30) bands++;
    }
    expect(bands, 3);
    expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
  });

  test('printer address parsing', () {
    expect(parseTarget('192.168.1.50'), (host: '192.168.1.50', port: 9100));
    expect(parseTarget(' 10.0.0.7:9101 '), (host: '10.0.0.7', port: 9101));
  });
}
