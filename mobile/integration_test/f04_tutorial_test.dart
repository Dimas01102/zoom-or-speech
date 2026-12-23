// F04 Konten Tutorial
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/scan/pages/camera_permission_page.dart';
import 'package:mobile/features/scan/pages/scan_page.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F04 Konten Tutorial', () {
    Future<Dunia> bukaTutorial(WidgetTester tester, bool tamu, [Dunia? dunia]) async {
      final d = await masukBeranda(tester, tamu, dunia);
      await tekan(tester, tab('Tutorial'));
      return d;
    }

    kasusSemuaAkun('TC-F04-01', 'daftar dan detail tutorial', (tester, tamu) async {
      await bukaTutorial(tester, tamu);
      await tekan(tester, find.text('Cara Memindai'));
      expect(find.byType(TutorialDetailPage), findsOneWidget);
      expect(find.text('Buka kamera'), findsOneWidget);
      await kembali(tester);
      expect(find.byType(TutorialDetailPage), findsNothing);
    });

    kasusSemuaAkun('TC-F04-02', 'Coba Pindai Sekarang membuka alur kamera', (tester, tamu) async {
      await bukaTutorial(tester, tamu);
      await tekan(tester, find.text('Cara Memindai'));
      final coba = find.text('Coba Pindai Sekarang');
      await tester.scrollUntilVisible(
        coba,
        200,
        scrollable: find.descendant(of: find.byType(TutorialDetailPage), matching: find.byType(Scrollable)).first,
      );
      await tekan(tester, coba);
      expect(find.byWidgetPredicate((w) => w is CameraPermissionPage || w is ScanPage), findsOneWidget);
    });

    kasusSemuaAkun('TC-F04-03', 'gagal dimuat lalu Coba lagi', (tester, tamu) async {
      final d = await bukaTutorial(tester, tamu, Dunia()..api.gagalKonten = true);
      expect(find.text('Gagal memuat konten tutorial. Cek koneksi internet.'), findsOneWidget);
      d.api.gagalKonten = false;
      await tekan(tester, find.text('Coba lagi'));
      expect(find.text('Cara Memindai'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F04-04', 'konten kosong', (tester, tamu) async {
      await bukaTutorial(tester, tamu, Dunia()..api.kontenKosong = true);
      expect(find.text('Belum ada konten tutorial.'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F04-05', 'tarik untuk memuat ulang', (tester, tamu) async {
      final d = await bukaTutorial(tester, tamu);
      final sebelum = d.api.jumlahAmbilKonten;
      await tester.fling(find.text('Cara Memindai'), const Offset(0, 400), 1000);
      await jeda(tester, 2000);
      expect(d.api.jumlahAmbilKonten, greaterThan(sebelum));
    });
  });
}
