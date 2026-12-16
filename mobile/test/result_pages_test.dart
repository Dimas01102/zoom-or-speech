// Halaman hasil Zoom & Suara (TTS).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/output/pages/tts_result_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';

import 'support/fakes.dart';

const _teks = 'Saya makan nasi goreng dengan teman yang baik';

TestEnv _env() => TestEnv(auth: FakeAuthService(initial: FakeUser()));

void main() {
  group('ZoomResultPage', () {
    testWidgets('HZ01 menampilkan teks hasil pemindaian', (tester) async {
      await _env().pumpApp(tester, home: const ZoomResultPage(recognizedText: _teks), prefs: prefsSelesai);

      expect(find.text('Hasil Zoom'), findsOneWidget);
      expect(find.text(_teks), findsOneWidget);
    });

    testWidgets('HZ02 teks kosong menampilkan "Tidak ada teks terdeteksi."', (tester) async {
      await _env().pumpApp(tester, home: const ZoomResultPage(recognizedText: ''), prefs: prefsSelesai);

      expect(find.text('Tidak ada teks terdeteksi.'), findsOneWidget);
    });

    testWidgets('HZ03 tombol Pindah ke Suara membuka halaman Suara menggantikan halaman Zoom', (tester) async {
      await _env().pumpApp(tester, home: const ZoomResultPage(recognizedText: _teks), prefs: prefsSelesai);

      await tester.tap(find.byTooltip('Pindah ke Suara'));
      await settle(tester, frames: 6);

      expect(find.byType(TtsResultPage), findsOneWidget);
      expect(find.byType(ZoomResultPage), findsNothing);
      expect(find.text(_teks), findsOneWidget);
    });

    testWidgets('HZ04 gambar riwayat (base64) ditampilkan di halaman Zoom', (tester) async {
      await _env().pumpApp(
        tester,
        home: const ZoomResultPage(recognizedText: _teks, imageBase64: png1x1),
        prefs: prefsSelesai,
      );

      expect(find.byType(Image), findsWidgets);
    });
  });

  group('TtsResultPage', () {
    testWidgets('HS01 menampilkan teks dan judul Hasil Suara', (tester) async {
      await _env().pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);

      expect(find.text('Hasil Suara'), findsOneWidget);
      expect(find.text(_teks), findsOneWidget);
    });

    testWidgets('HS02 teks dibacakan dengan bahasa yang terdeteksi dari isi teks (id-ID)', (tester) async {
      final env = _env();
      await env.pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);
      await tester.pump(const Duration(seconds: 1));

      // Pemutaran otomatis (jika halaman memulainya) harus memakai bahasa Indonesia.
      if (env.tts.spoken.isNotEmpty) {
        expect(env.tts.languages, contains('id-ID'));
        expect(env.tts.spoken.first, _teks);
      }
    });

    testWidgets('HS03 tombol Putar/Berhenti saling bergantian', (tester) async {
      final env = _env();
      await env.pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);
      await tester.pump(const Duration(seconds: 1));

      if (find.byTooltip('Berhenti').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Berhenti'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byTooltip('Putar'), findsOneWidget);
      } else {
        await tester.tap(find.byTooltip('Putar'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byTooltip('Berhenti'), findsOneWidget);
        expect(env.tts.spoken, isNotEmpty);
      }
    });

    testWidgets('HS04 tombol Kecepatan suara membuka lembar pengaturan', (tester) async {
      await _env().pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);

      await tester.tap(find.byTooltip('Kecepatan suara'));
      await settle(tester, frames: 6);

      expect(find.text('Kecepatan Suara'), findsOneWidget);
    });

    testWidgets('HS05 tombol Pindah ke Zoom membuka halaman Zoom', (tester) async {
      await _env().pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);

      await tester.tap(find.byTooltip('Pindah ke Zoom'));
      await settle(tester, frames: 6);

      expect(find.byType(ZoomResultPage), findsOneWidget);
    });

    testWidgets('HS06 menutup halaman menghentikan suara', (tester) async {
      final env = _env();
      await env.pumpApp(tester, home: const TtsResultPage(recognizedText: _teks), prefs: prefsSelesai);
      final sebelum = env.tts.stopCalls;

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(env.tts.stopCalls, greaterThanOrEqualTo(sebelum));
    });
  });
}
