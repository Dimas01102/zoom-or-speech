import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/jpeg_meta.dart';

/// Membangun header JPEG minimal (SOI, APP1/EXIF opsional, SOF0).
Uint8List _jpeg({required int w, required int h, int? orientation, bool bigEndian = false}) {
  final b = BytesBuilder();
  b.add([0xFF, 0xD8]);
  if (orientation != null) {
    List<int> int16(int v) => bigEndian ? [v >> 8, v & 0xFF] : [v & 0xFF, v >> 8];
    List<int> int32(int v) => bigEndian
        ? [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF]
        : [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF];
    final exif = <int>[
      0x45, 0x78, 0x69, 0x66, 0, 0, // "Exif\0\0"
      ...(bigEndian ? [0x4D, 0x4D, 0, 0x2A] : [0x49, 0x49, 0x2A, 0]),
      ...int32(8), // offset IFD0
      ...int16(1), // jumlah entri
      ...int16(0x0112), ...int16(3), ...int32(1), ...int16(orientation), 0, 0,
      ...int32(0),
    ];
    final len = exif.length + 2;
    b.add([0xFF, 0xE1, len >> 8, len & 0xFF, ...exif]);
  }
  b.add([0xFF, 0xC0, 0, 17, 8, h >> 8, h & 0xFF, w >> 8, w & 0xFF, 3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1]);
  return b.toBytes();
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('jpegmeta'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<String> write(String name, List<int> bytes) async {
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes);
    return f.path;
  }

  group('getter', () {
    test('orientasi 1-4 tidak menukar sumbu', () {
      const m = JpegMeta(rawWidth: 400, rawHeight: 300, orientation: 3);
      expect(m.swapsAxes, isFalse);
      expect((m.width, m.height), (400, 300));
    });

    test('orientasi 5-8 menukar sumbu', () {
      const m = JpegMeta(rawWidth: 400, rawHeight: 300, orientation: 6);
      expect(m.swapsAxes, isTrue);
      expect((m.width, m.height), (300, 400));
    });
  });

  group('JpegMeta.read', () {
    test('tanpa EXIF: orientasi 1', () async {
      final m = await JpegMeta.read(await write('a.jpg', _jpeg(w: 640, h: 480)));
      expect(m, isNotNull);
      expect((m!.rawWidth, m.rawHeight, m.orientation), (640, 480, 1));
    });

    test('EXIF little-endian orientasi 6', () async {
      final m = await JpegMeta.read(await write('b.jpg', _jpeg(w: 640, h: 480, orientation: 6)));
      expect(m!.orientation, 6);
      expect((m.width, m.height), (480, 640));
    });

    test('EXIF big-endian orientasi 8', () async {
      final m = await JpegMeta.read(
        await write('c.jpg', _jpeg(w: 100, h: 200, orientation: 8, bigEndian: true)),
      );
      expect(m!.orientation, 8);
    });

    test('orientasi EXIF di luar 1-8 diabaikan', () async {
      final m = await JpegMeta.read(await write('d.jpg', _jpeg(w: 10, h: 20, orientation: 9)));
      expect(m!.orientation, 1);
    });

    test('bukan JPEG menghasilkan null', () async {
      expect(await JpegMeta.read(await write('e.jpg', [1, 2, 3, 4])), isNull);
    });

    test('berkas kosong menghasilkan null', () async {
      expect(await JpegMeta.read(await write('f.jpg', [])), isNull);
    });

    test('berkas tidak ada menghasilkan null', () async {
      expect(await JpegMeta.read('${dir.path}/tidak_ada.jpg'), isNull);
    });

    test('JPEG terpotong sebelum SOF menghasilkan null', () async {
      expect(await JpegMeta.read(await write('g.jpg', [0xFF, 0xD8, 0xFF, 0xE0, 0, 4])), isNull);
    });

    test('dimensi nol menghasilkan null', () async {
      expect(await JpegMeta.read(await write('h.jpg', _jpeg(w: 0, h: 0))), isNull);
    });
  });
}
