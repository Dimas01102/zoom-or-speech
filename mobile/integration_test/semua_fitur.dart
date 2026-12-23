// Menjalankan seluruh test case per fitur dalam satu kali build.
//   flutter test integration_test/semua_fitur.dart
import 'f00_umum_test.dart' as f00;
import 'f01_login_logout_test.dart' as f01;
import 'f02_scan_zoom_test.dart' as f02;
import 'f03_suara_test.dart' as f03;
import 'f04_tutorial_test.dart' as f04;
import 'f05_personalisasi_test.dart' as f05;
import 'f06_riwayat_test.dart' as f06;

void main() {
  f00.main();
  f01.main();
  f02.main();
  f03.main();
  f04.main();
  f05.main();
  f06.main();
}
