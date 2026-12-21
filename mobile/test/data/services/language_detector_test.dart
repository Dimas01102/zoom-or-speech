import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/language_detector.dart';

void main() {
  group('LanguageDetector.detect', () {
    test('teks Inggris', () {
      expect(
        LanguageDetector.detect('The cat is on the table and it is happy'),
        'en-US',
      );
    });

    test('teks Indonesia', () {
      expect(
        LanguageDetector.detect('Saya sudah makan dan akan pergi ke pasar'),
        'id-ID',
      );
    });

    test('huruf besar/kecil tidak berpengaruh', () {
      expect(LanguageDetector.detect('THE CAT IS ON THE MAT'), 'en-US');
    });

    test('teks kurang dari 3 kata menghasilkan null', () {
      expect(LanguageDetector.detect('the is'), isNull);
      expect(LanguageDetector.detect(''), isNull);
    });

    test('tanpa kata fungsi dikenal menghasilkan null', () {
      expect(LanguageDetector.detect('apel jeruk mangga pisang'), isNull);
    });

    test('hanya satu kata Inggris dikenal menghasilkan null', () {
      expect(LanguageDetector.detect('hello world the'), isNull);
    });

    test('campuran seimbang menghasilkan null', () {
      expect(LanguageDetector.detect('the and yang dan'), isNull);
    });

    test('angka dan tanda baca diabaikan', () {
      expect(LanguageDetector.detect('123 the, is; 456 and... on!'), 'en-US');
    });
  });

  group('LanguageDetector.segment', () {
    test('kalimat Indonesia murni menjadi satu potongan', () {
      expect(
        LanguageDetector.segment(
          'Saya makan nasi goreng dengan teman yang baik.',
        ),
        const [
          TtsSegment(
            text: 'Saya makan nasi goreng dengan teman yang baik.',
            language: 'id-ID',
          ),
        ],
      );
    });

    test('kalimat Inggris murni menjadi satu potongan', () {
      expect(
        LanguageDetector.segment('The cat is on the table and it is happy.'),
        const [
          TtsSegment(
            text: 'The cat is on the table and it is happy.',
            language: 'en-US',
          ),
        ],
      );
    });

    test('kata Inggris di tengah kalimat Indonesia memakai logat Inggris', () {
      expect(
        LanguageDetector.segment(
          'Saya suka membaca buku The Great Gatsby yang sangat menarik.',
        ),
        const [
          TtsSegment(text: 'Saya suka membaca buku', language: 'id-ID'),
          TtsSegment(text: 'The Great Gatsby', language: 'en-US'),
          TtsSegment(text: 'yang sangat menarik.', language: 'id-ID'),
        ],
      );
    });

    test(
      'kata serapan/kata Inggris dalam kalimat Indonesia dipecah per frasa',
      () {
        expect(
          LanguageDetector.segment('Saya suka main game online di rumah.'),
          const [
            TtsSegment(text: 'Saya suka main', language: 'id-ID'),
            TtsSegment(text: 'game online', language: 'en-US'),
            TtsSegment(text: 'di rumah.', language: 'id-ID'),
          ],
        );
      },
    );

    test('kata tak dikenal mengikuti kata Inggris terdekat', () {
      expect(LanguageDetector.segment('Baca file README ini'), const [
        TtsSegment(text: 'Baca', language: 'id-ID'),
        TtsSegment(text: 'file README', language: 'en-US'),
        TtsSegment(text: 'ini', language: 'id-ID'),
      ]);
    });

    test('teks ambigu memakai bahasa default', () {
      expect(LanguageDetector.segment('xyz', defaultLanguage: 'en-US'), const [
        TtsSegment(text: 'xyz', language: 'en-US'),
      ]);
    });

    test('teks kosong tidak menghasilkan potongan', () {
      expect(LanguageDetector.segment('   '), isEmpty);
    });
  });
}
