import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/language_detector.dart';

void main() {
  group('LanguageDetector.detect', () {
    test('teks Inggris', () {
      expect(LanguageDetector.detect('The cat is on the table and it is happy'), 'en-US');
    });

    test('teks Indonesia', () {
      expect(LanguageDetector.detect('Saya sudah makan dan akan pergi ke pasar'), 'id-ID');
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
}
