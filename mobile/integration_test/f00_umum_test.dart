// F00 Onboarding, tur fitur, navigasi
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/shared/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F00 Onboarding, tur fitur, navigasi', () {
    kasusSemuaAkun('TC-F00-01', 'onboarding: Lanjut, Lanjut, Mulai ke Beranda', (tester, tamu) async {
      await mulai(tester, Dunia(), onboarding: false);
      await login(tester, tamu: tamu);
      await tekan(tester, find.text('Lanjut'));
      await tekan(tester, find.text('Lanjut'));
      await tekan(tester, find.text('Mulai'));
      expect(find.byType(MainShell), findsOneWidget);
    });

    kasusSemuaAkun('TC-F00-02', 'onboarding dilewati dan tersimpan', (tester, tamu) async {
      await mulai(tester, Dunia(), onboarding: false);
      await login(tester, tamu: tamu);
      await tekan(tester, find.text('Lewati'));
      expect(find.byType(MainShell), findsOneWidget);
      final p = await SharedPreferences.getInstance();
      expect(p.getBool('onboarding_completed'), isTrue);
    });

    kasusSemuaAkun('TC-F00-03', 'tur fitur tampil, dilewati, dan tersimpan', (tester, tamu) async {
      await mulai(tester, Dunia(), tur: false);
      await login(tester, tamu: tamu);
      await tunggu(tester, find.textContaining('Tekan ini lalu foto teksnya'));
      await tekan(tester, find.text('Lewati'));
      final p = await SharedPreferences.getInstance();
      expect(p.getBool('feature_tour_completed'), isTrue);
    });

    kasusSemuaAkun('TC-F00-04', 'navigasi Tutorial, Pengaturan, Beranda', (tester, tamu) async {
      await masukBeranda(tester, tamu);
      await tekan(tester, tab('Tutorial'));
      expect(tabAktif(tester), 2);
      await tekan(tester, tab('Pengaturan'));
      expect(tabAktif(tester), 3);
      await tekan(tester, tab('Beranda'));
      expect(tabAktif(tester), 0);
    });
  });
}
