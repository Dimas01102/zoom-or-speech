import 'dart:io';
import 'dart:typed_data';

/// Membaca dimensi dan orientasi EXIF foto JPEG langsung dari header berkas,
/// tanpa melakukan decode piksel.
class JpegMeta {
  const JpegMeta({required this.rawWidth, required this.rawHeight, required this.orientation});

  final int rawWidth;
  final int rawHeight;

  /// Nilai EXIF Orientation (1-8); 1 berarti orientasi normal.
  final int orientation;

  bool get swapsAxes => orientation >= 5 && orientation <= 8;

  /// Dimensi foto setelah orientasi EXIF diterapkan, sama dengan yang
  /// ditampilkan kepada pengguna dan digunakan sebagai acuan koordinat ML Kit.
  int get width => swapsAxes ? rawHeight : rawWidth;
  int get height => swapsAxes ? rawWidth : rawHeight;

  static Future<JpegMeta?> read(String path) async {
    RandomAccessFile? raf;
    try {
      raf = await File(path).open();
      final head = await raf.read(2);
      if (head.length < 2 || head[0] != 0xFF || head[1] != 0xD8) return null;

      var orientation = 1;
      for (var guard = 0; guard < 64; guard++) {
        // Cari penanda (marker) berikutnya.
        var b = await raf.readByte();
        while (b != 0xFF) {
          if (b == -1) return null;
          b = await raf.readByte();
        }
        var marker = await raf.readByte();
        while (marker == 0xFF) {
          marker = await raf.readByte();
        }
        if (marker == -1) return null;
        if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7) || marker == 0x01) continue;
        if (marker == 0xD9 || marker == 0xDA) return null;

        final lenBytes = await raf.read(2);
        if (lenBytes.length < 2) return null;
        final len = (lenBytes[0] << 8) | lenBytes[1];
        if (len < 2) return null;
        final dataLen = len - 2;

        final isSof = marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
        if (isSof) {
          final d = await raf.read(5);
          if (d.length < 5) return null;
          final h = (d[1] << 8) | d[2];
          final w = (d[3] << 8) | d[4];
          if (w == 0 || h == 0) return null;
          return JpegMeta(rawWidth: w, rawHeight: h, orientation: orientation);
        }
        if (marker == 0xE1 && dataLen >= 14 && dataLen < 65536) {
          final d = await raf.read(dataLen);
          orientation = _exifOrientation(d) ?? orientation;
        } else {
          await raf.setPosition(await raf.position() + dataLen);
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      await raf?.close();
    }
  }

  static int? _exifOrientation(Uint8List d) {
    // Segmen diawali "Exif\0\0", dilanjutkan header TIFF.
    if (d.length < 14 || d[0] != 0x45 || d[1] != 0x78 || d[2] != 0x69 || d[3] != 0x66) return null;
    final little = d[6] == 0x49;
    int u16(int o) => little ? d[o] | (d[o + 1] << 8) : (d[o] << 8) | d[o + 1];
    int u32(int o) => little
        ? d[o] | (d[o + 1] << 8) | (d[o + 2] << 16) | (d[o + 3] << 24)
        : (d[o] << 24) | (d[o + 1] << 16) | (d[o + 2] << 8) | d[o + 3];
    const t = 6; // posisi awal header TIFF
    if (t + 8 > d.length) return null;
    final ifd = t + u32(t + 4);
    if (ifd + 2 > d.length) return null;
    final count = u16(ifd);
    for (var i = 0; i < count; i++) {
      final e = ifd + 2 + i * 12;
      if (e + 12 > d.length) return null;
      if (u16(e) == 0x0112) {
        final v = u16(e + 8);
        return (v >= 1 && v <= 8) ? v : null;
      }
    }
    return null;
  }
}