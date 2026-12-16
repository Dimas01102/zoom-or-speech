import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/user_setting.dart';

void main() {
  group('UserSetting.fromJson', () {
    test('kecepatan_suara bertipe num', () {
      final s = UserSetting.fromJson({'bahasa': 'en', 'kecepatan_suara': 1});
      expect(s.bahasa, 'en');
      expect(s.kecepatanSuara, 1.0);
    });

    test('kecepatan_suara bertipe double', () {
      expect(UserSetting.fromJson({'kecepatan_suara': 0.75}).kecepatanSuara, 0.75);
    });

    test('kecepatan_suara bertipe String (kolom float PostgreSQL)', () {
      expect(UserSetting.fromJson({'kecepatan_suara': '0.8'}).kecepatanSuara, 0.8);
    });

    test('String tidak valid memakai nilai default', () {
      expect(UserSetting.fromJson({'kecepatan_suara': 'abc'}).kecepatanSuara, 0.5);
    });

    test('field hilang atau null memakai default', () {
      final s = UserSetting.fromJson({'bahasa': null});
      expect(s.bahasa, 'id');
      expect(s.kecepatanSuara, 0.5);
    });
  });

  test('defaultValue adalah id dengan kecepatan 0.5', () {
    expect(UserSetting.defaultValue.bahasa, 'id');
    expect(UserSetting.defaultValue.kecepatanSuara, 0.5);
  });

  group('copyWith', () {
    const base = UserSetting(bahasa: 'id', kecepatanSuara: 0.5);

    test('mengganti bahasa saja', () {
      final s = base.copyWith(bahasa: 'en');
      expect(s.bahasa, 'en');
      expect(s.kecepatanSuara, 0.5);
    });

    test('mengganti kecepatan saja', () {
      final s = base.copyWith(kecepatanSuara: 1.0);
      expect(s.bahasa, 'id');
      expect(s.kecepatanSuara, 1.0);
    });

    test('tanpa argumen menghasilkan nilai sama', () {
      final s = base.copyWith();
      expect(s.bahasa, base.bahasa);
      expect(s.kecepatanSuara, base.kecepatanSuara);
    });
  });
}
