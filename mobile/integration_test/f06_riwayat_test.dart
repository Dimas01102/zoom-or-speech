// F06 Riwayat
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/shared/main_nav_bar.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';
import 'package:mobile/features/output/pages/tts_result_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F06 Riwayat', () {
    Future<Dunia> bukaRiwayat(WidgetTester tester, [Dunia? dunia]) async {
      final d = await masukBeranda(tester, false, dunia ?? (Dunia()..api.isiHistory()));
      await tekan(tester, tab('Riwayat'));
      return d;
    }

    testWidgets('TC-F06-01 [Tamu] Riwayat terkunci dari Beranda', (tester) async {
      await masukBeranda(tester, true);
      await tekan(tester, tab('Riwayat'));
      expect(find.text('Anda belum Login'), findsOneWidget);
      expect(tabAktif(tester), 0);
      await tester.tapAt(const Offset(10, 60));
      await jeda(tester);
      expect(find.text('Anda belum Login'), findsNothing);
    });

    testWidgets('TC-F06-02 [Tamu] Riwayat terkunci dari detail tutorial', (tester) async {
      await masukBeranda(tester, true);
      await tekan(tester, tab('Tutorial'));
      await tekan(tester, find.text('Cara Memindai'));
      await tekan(tester, tab('Riwayat'));
      expect(find.text('Anda belum Login'), findsOneWidget);
    });

    testWidgets('TC-F06-03 [Google] riwayat kosong', (tester) async {
      await bukaRiwayat(tester, Dunia());
      expect(find.text('Belum ada riwayat pemindaian.'), findsOneWidget);
    });

    testWidgets('TC-F06-04 [Google] hasil scan muncul di riwayat', (tester) async {
      await masukBeranda(tester, false);
      await bukaScan(tester);
      await foto(tester);
      await tekan(tester, find.byTooltip('Zoom'));
      await kembali(tester);
      await tekan(tester, tab('Riwayat'));
      expect(find.text(teksUji), findsOneWidget);
    });

    testWidgets('TC-F06-05 [Google] buka ulang hasil Zoom dan Suara', (tester) async {
      await bukaRiwayat(tester);
      await tekan(tester, find.text('Resep dokter'));
      expect(find.byType(ZoomResultPage), findsOneWidget);
      await kembali(tester);
      await tekan(tester, find.text('Label obat'));
      expect(find.byType(TtsResultPage), findsOneWidget);
    });

    testWidgets('TC-F06-06 [Google] geser hapus lalu Batal', (tester) async {
      final d = await bukaRiwayat(tester);
      await tester.drag(find.text('Resep dokter'), const Offset(-600, 0));
      await jeda(tester);
      await tekan(tester, find.text('Batal'));
      expect(d.api.history, hasLength(2));
      expect(find.text('Resep dokter'), findsOneWidget);
    });

    testWidgets('TC-F06-07 [Google] geser lalu Hapus', (tester) async {
      final d = await bukaRiwayat(tester);
      await tester.drag(find.text('Resep dokter'), const Offset(-600, 0));
      await jeda(tester);
      await tekan(tester, find.widgetWithText(TextButton, 'Hapus'));
      await tunggu(tester, find.text('Resep dokter'), hilang: true);
      expect(d.api.history.single.id, 2);
    });

    testWidgets('TC-F06-08 [Google] pilih banyak lalu hapus', (tester) async {
      final d = await bukaRiwayat(tester);
      await tekan(tester, find.byIcon(Icons.checklist));
      await tekan(tester, find.text('Resep dokter'));
      await tekan(tester, find.text('Label obat'));
      await tekan(tester, find.byIcon(Icons.delete_outline));
      await tekan(tester, find.widgetWithText(TextButton, 'Hapus'));
      expect(d.api.history, isEmpty);
    });

    testWidgets('TC-F06-09 [Google] batalkan mode pilih', (tester) async {
      final d = await bukaRiwayat(tester);
      await tekan(tester, find.byIcon(Icons.checklist));
      await tekan(tester, find.text('Resep dokter'));
      await tekan(tester, find.byIcon(Icons.close));
      expect(find.byType(Checkbox), findsNothing);
      expect(d.api.history, hasLength(2));
    });

    testWidgets('TC-F06-10 [Google] gagal dimuat lalu Coba lagi', (tester) async {
      final d = await bukaRiwayat(
        tester,
        Dunia()
          ..api.isiHistory()
          ..api.gagalHistory = true,
      );
      expect(find.text('Gagal memuat riwayat. Cek koneksi internet.'), findsOneWidget);
      d.api.gagalHistory = false;
      await tekan(tester, find.text('Coba lagi'));
      expect(find.text('Resep dokter'), findsOneWidget);
    });
  });
}
