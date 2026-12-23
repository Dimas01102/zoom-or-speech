// F05 Personalisasi bahasa dan kecepatan suara
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F05 Personalisasi bahasa dan kecepatan suara', () {
    Future<Dunia> bukaPengaturan(WidgetTester tester, bool tamu, [Dunia? dunia]) async {
      final d = await masukBeranda(tester, tamu, dunia);
      await tekan(tester, tab('Pengaturan'));
      return d;
    }

    kasusSemuaAkun('TC-F05-01', 'bahasa Inggris berlaku di menu dan tutorial', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu);
      await tekan(tester, find.text('Inggris'));
      expect(d.api.setting.bahasa, 'en');
      expect(tab('Home'), findsOneWidget);
      await tekan(tester, tab('Tutorial'));
      await tekan(tester, find.text('How to Scan'));
      expect(find.descendant(of: find.byType(TutorialDetailPage), matching: find.text('How to Scan')), findsOneWidget);
    });

    kasusSemuaAkun('TC-F05-02', 'bahasa dikembalikan ke Indonesia', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu);
      await tekan(tester, find.text('Inggris'));
      await tekan(tester, find.text('Indonesian'));
      expect(d.api.setting.bahasa, 'id');
      expect(tab('Beranda'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F05-03', 'bahasa tetap tersimpan setelah aplikasi dibuka ulang', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu);
      await tekan(tester, find.text('Inggris'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await mulai(tester, d);
      await tunggu(tester, tab('Home'));
    });

    kasusSemuaAkun('TC-F05-04', 'geser slider menyimpan kecepatan dan memutar contoh', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu);
      await tester.drag(find.byType(Slider), const Offset(-400, 0));
      await jeda(tester, 1500);
      expect(d.api.setting.kecepatanSuara, 0.125);
      expect(d.tts.rate, 0.125);
      expect(d.tts.diucapkan, isNotEmpty);
    });

    kasusSemuaAkun('TC-F05-05', 'contoh suara mengikuti bahasa Inggris', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu);
      await tekan(tester, find.text('Inggris'));
      await tester.drag(find.byType(Slider), const Offset(-400, 0));
      await jeda(tester, 1500);
      expect(d.tts.bahasa, 'en-US');
      expect(d.tts.diucapkan.last, startsWith('Hello'));
    });

    kasusSemuaAkun('TC-F05-06', 'data server yang terlambat tidak menimpa pilihan', (tester, tamu) async {
      final d = await bukaPengaturan(tester, tamu, Dunia()..api.tahanSetting = Completer<void>());
      await tester.drag(find.byType(Slider), const Offset(-400, 0));
      await jeda(tester);
      d.api.tahanSetting!.complete();
      await jeda(tester);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 0);
      expect(d.api.setting.kecepatanSuara, 0.125);
    });
  });
}
