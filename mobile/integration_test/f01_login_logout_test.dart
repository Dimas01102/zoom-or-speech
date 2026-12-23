// F01 Login dan Logout
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/shared/main_shell.dart';

import 'support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('F01 Login dan Logout', () {
    testWidgets('TC-F01-01 halaman login menampilkan tombol Google dan Tamu', (tester) async {
      await mulai(tester, Dunia());
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F01-02', 'login berhasil dan data dikirim ke backend', (tester, tamu) async {
      final d = await masukBeranda(tester, tamu);
      expect(find.byType(MainShell), findsOneWidget);
      expect(d.api.logins, [tamu ? ('Tamu', null) : ('Budi', 'budi@contoh.com')]);
    });

    kasusSemuaAkun('TC-F01-03', 'tetap masuk walau /auth/login gagal', (tester, tamu) async {
      await masukBeranda(tester, tamu, Dunia()..api.gagalLogin = true);
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('TC-F01-04 [Google] login dibatalkan: pesan tampil, tetap di login', (tester) async {
      final d = Dunia()..auth.batalkanGoogle = true;
      await mulai(tester, d);
      await login(tester, tamu: false);
      expect(find.text('Login Google dibatalkan pengguna.'), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);
      expect(d.api.logins, isEmpty);
    });

    kasusSemuaAkun('TC-F01-05', 'logout: Batal tetap masuk, Keluar ke login', (tester, tamu) async {
      await masukBeranda(tester, tamu);
      await tekan(tester, tab('Pengaturan'));
      final keluar = find.widgetWithText(OutlinedButton, 'Keluar');
      await tester.ensureVisible(keluar);
      await tekan(tester, keluar);
      await tekan(tester, find.text('Batal'));
      expect(find.byType(MainShell), findsOneWidget);
      await tekan(tester, keluar);
      await tekan(tester, find.widgetWithText(TextButton, 'Keluar'));
      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
    });

    kasusSemuaAkun('TC-F01-06', 'login ulang mulai lagi di Beranda', (tester, tamu) async {
      await masukBeranda(tester, tamu);
      await tekan(tester, tab('Pengaturan'));
      final keluar = find.widgetWithText(OutlinedButton, 'Keluar');
      await tester.ensureVisible(keluar);
      await tekan(tester, keluar);
      await tekan(tester, find.widgetWithText(TextButton, 'Keluar'));
      await login(tester, tamu: tamu);
      expect(tabAktif(tester), 0);
    });

    kasusSemuaAkun('TC-F01-07', 'aplikasi ditutup saat sinkron login tidak melempar error', (tester, tamu) async {
      final d = Dunia()..api.tahanLogin = Completer<void>();
      await mulai(tester, d);
      await login(tester, tamu: tamu);
      await tester.pumpWidget(const SizedBox());
      d.api.tahanLogin!.complete();
      await jeda(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
