import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/history_entry.dart';

void main() {
  group('HistoryEntry.fromJson', () {
    test('memetakan semua kolom', () {
      final e = HistoryEntry.fromJson({
        'id_history': 7,
        'id_user': 3,
        'waktu_scan': '2025-01-02T03:04:05.000Z',
        'type': 'zoom',
        'teks_hasil': 'halo',
        'gambar': 'abc',
      });
      expect(e.id, 7);
      expect(e.idUser, 3);
      expect(e.waktuScan, DateTime.parse('2025-01-02T03:04:05.000Z'));
      expect(e.type, 'zoom');
      expect(e.teksHasil, 'halo');
      expect(e.gambar, 'abc');
    });

    test('id_history dan gambar boleh null', () {
      final e = HistoryEntry.fromJson({
        'id_history': null,
        'id_user': 1,
        'waktu_scan': '2025-01-02T03:04:05Z',
        'type': 'tts',
        'teks_hasil': 'x',
        'gambar': null,
      });
      expect(e.id, isNull);
      expect(e.gambar, isNull);
    });

    test('field wajib hilang melempar error', () {
      expect(
        () => HistoryEntry.fromJson({'id_user': 1, 'type': 'tts', 'teks_hasil': 'x'}),
        throwsA(isA<TypeError>()),
      );
    });

    test('tanggal tidak valid melempar FormatException', () {
      expect(
        () => HistoryEntry.fromJson({
          'id_user': 1,
          'waktu_scan': 'bukan-tanggal',
          'type': 'tts',
          'teks_hasil': 'x',
        }),
        throwsFormatException,
      );
    });
  });
}
