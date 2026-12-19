import 'dart:typed_data';

/// 1-bit image: one bit per pixel, 1 = black, rows packed MSB first.
class Bitmap {
  Bitmap(this.width, this.height, this.bits) : widthBytes = (width + 7) >> 3;
  final int width;
  final int height;
  final int widthBytes;
  final Uint8List bits;
}

/// Converts RGBA pixels to a 1-bit bitmap (dark pixels become black dots).
Bitmap toBitmap(Uint8List rgba, int width, int height, {int threshold = 150}) {
  final wb = (width + 7) >> 3;
  final out = Uint8List(wb * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final a = rgba[i + 3];
      final lum = (rgba[i] * 299 + rgba[i + 1] * 587 + rgba[i + 2] * 114) ~/ 1000;
      if (a > 127 && lum < threshold) {
        out[y * wb + (x >> 3)] |= 0x80 >> (x & 7);
      }
    }
  }
  return Bitmap(width, height, out);
}

/// ESC/POS bytes: init, raster image in bands (safe for small printer buffers),
/// feed, optional cash drawer pulse, cut.
Uint8List escposRaster(Bitmap bmp, {bool openDrawer = false, int band = 128}) {
  final b = BytesBuilder();
  b.add(const [0x1B, 0x40]); // ESC @
  for (var y = 0; y < bmp.height; y += band) {
    final h = (bmp.height - y) < band ? (bmp.height - y) : band;
    final wb = bmp.widthBytes;
    b.add([0x1D, 0x76, 0x30, 0x00, wb & 0xFF, (wb >> 8) & 0xFF, h & 0xFF, (h >> 8) & 0xFF]);
    b.add(Uint8List.sublistView(bmp.bits, y * wb, (y + h) * wb));
  }
  b.add(const [0x1B, 0x64, 0x04]); // feed 4 lines
  if (openDrawer) b.add(const [0x1B, 0x70, 0x00, 0x19, 0xFA]); // ESC p 0
  b.add(const [0x1D, 0x56, 0x42, 0x00]); // partial cut
  return b.toBytes();
}

/// "192.168.1.50" or "192.168.1.50:9100"
({String host, int port}) parseTarget(String target) {
  final t = target.trim();
  final i = t.lastIndexOf(':');
  if (i > 0) {
    final port = int.tryParse(t.substring(i + 1));
    if (port != null) return (host: t.substring(0, i), port: port);
  }
  return (host: t, port: 9100);
}
