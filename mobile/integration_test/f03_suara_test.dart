// F03 Mode Suara (TTS)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/output/pages/tts_result_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F03 Mode Suara (TTS)', () {
    Future<Dunia> bukaSuara(WidgetTester tester, bool tamu) async {
      final d = await masukBeranda(tester, tamu);
      await bukaScan(tester);
      await foto(tester);
      await tekan(tester, find.byTooltip('Suara'));
      await tunggu(tester, find.byTooltip('Berhenti'));
      return d;
    }

    kasusSemuaAkun('TC-F03-01', 'teks dibacakan dan riwayat tts tersimpan', (tester, tamu) async {
      final d = await bukaSuara(tester, tamu);
      expect(find.byType(TtsResultPage), findsOneWidget);
      expect(d.tts.diucapkan.join(' '), contains('obat'));
      expect(d.api.history.single.type, 'tts');
      expect(d.api.aktivitas, contains('tts'));
    });

    kasusSemuaAkun('TC-F03-02', 'berhenti lalu putar lagi', (tester, tamu) async {
      await bukaSuara(tester, tamu);
      await tekan(tester, find.byTooltip('Berhenti'));
      expect(find.byTooltip('Putar'), findsOneWidget);
      await tekan(tester, find.byTooltip('Putar'));
      expect(find.byTooltip('Berhenti'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F03-03', 'ubah kecepatan dari halaman hasil', (tester, tamu) async {
      final d = await bukaSuara(tester, tamu);
      await tekan(tester, find.byTooltip('Kecepatan suara'));
      await tester.drag(find.byType(Slider), const Offset(400, 0));
      await jeda(tester, 2000);
      expect(d.tts.rate, 1.0);
    });

    kasusSemuaAkun('TC-F03-04', 'pindah Suara ke Zoom dan kembali', (tester, tamu) async {
      await bukaSuara(tester, tamu);
      await tekan(tester, find.byTooltip('Pindah ke Zoom'));
      expect(find.byType(ZoomResultPage), findsOneWidget);
      await tekan(tester, find.byTooltip('Pindah ke Suara'));
      expect(find.byType(TtsResultPage), findsOneWidget);
    });

    kasusSemuaAkun('TC-F03-05', 'suara berhenti saat halaman hasil ditutup', (tester, tamu) async {
      final d = await bukaSuara(tester, tamu);
      final sebelum = d.tts.jumlahStop;
      await kembali(tester);
      expect(d.tts.jumlahStop, greaterThan(sebelum));
    });

    kasusSemuaAkun('TC-F03-06', 'suara berhenti saat aplikasi ditinggalkan', (tester, tamu) async {
      final d = await bukaSuara(tester, tamu);
      final sebelum = d.tts.jumlahStop;
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      // Kembalikan ke resumed sebelum pump, karena frame mati selama paused.
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await jeda(tester);
      expect(d.tts.jumlahStop, greaterThan(sebelum));
      expect(find.byTooltip('Putar'), findsOneWidget);
    });
  });
}
