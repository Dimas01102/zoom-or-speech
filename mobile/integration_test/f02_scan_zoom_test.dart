// F02 Pindai teks dan Zoom
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/shared/main_nav_bar.dart';
import 'package:mobile/features/scan/pages/camera_permission_page.dart';
import 'package:mobile/features/scan/pages/scan_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F02 Pindai teks dan Zoom', () {
    kasusSemuaAkun('TC-F02-01', 'kartu kamera dan tombol scan membuka alur kamera', (tester, tamu) async {
      await masukBeranda(tester, tamu);
      final alur = find.byWidgetPredicate((w) => w is CameraPermissionPage || w is ScanPage);
      for (final tombol in [find.text('Camera'), find.byType(MainScanFab)]) {
        await tester.tap(tombol);
        await tunggu(tester, alur);
        Navigator.of(tester.element(find.byType(Scaffold).last)).popUntil((r) => r.isFirst);
        await jeda(tester);
      }
    });

    kasusSemuaAkun('TC-F02-02', 'foto lalu Zoom menampilkan teks dan menyimpan riwayat', (tester, tamu) async {
      final d = await masukBeranda(tester, tamu);
      await bukaScan(tester);
      await foto(tester);
      await tekan(tester, find.byTooltip('Zoom'));
      expect(find.byType(ZoomResultPage), findsOneWidget);
      expect(find.text(teksUji), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(d.api.history.single.type, 'zoom');
      expect(d.api.aktivitas, contains('scan'));
    });

    kasusSemuaAkun('TC-F02-03', 'senter dinyalakan lalu mati otomatis setelah foto', (tester, tamu) async {
      final d = await masukBeranda(tester, tamu);
      await bukaScan(tester);
      await tekan(tester, find.byIcon(Icons.flash_off));
      expect(d.camera.isTorchOn, isTrue);
      await foto(tester);
      expect(d.camera.isTorchOn, isFalse);
    });

    kasusSemuaAkun('TC-F02-04', 'teks kosong memberi petunjuk dan tidak disimpan', (tester, tamu) async {
      final d = await masukBeranda(tester, tamu, Dunia()..ocr.hasil = '');
      await bukaScan(tester);
      await foto(tester);
      expect(find.textContaining('Teks belum terbaca'), findsOneWidget);
      expect(d.api.history, isEmpty);
    });

    kasusSemuaAkun('TC-F02-05', 'tombol back setelah foto untuk ambil ulang', (tester, tamu) async {
      await masukBeranda(tester, tamu);
      await bukaScan(tester);
      await foto(tester);
      expect(find.byTooltip('Zoom'), findsOneWidget);
      await tekan(tester, find.byIcon(Icons.arrow_back));
      expect(find.byType(ScanPage), findsOneWidget);
      expect(find.byTooltip('Zoom'), findsNothing);
    });
  });
}
