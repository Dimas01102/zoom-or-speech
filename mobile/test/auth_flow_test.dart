// Alur login: LoginPage, OnboardingPage, AuthGate (tanpa Firebase asli).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/pages/onboarding_page.dart';
import 'package:mobile/shared/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  group('LoginPage', () {
    testWidgets('LG01 menampilkan nama aplikasi dan dua tombol masuk', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);

      expect(find.text('JELAS'), findsWidgets);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
    });

    testWidgets('LG02 login Tamu: memanggil signInAsGuest lalu sinkron ke backend sebagai "Tamu"', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);

      await tester.tap(find.text('Lanjutkan sebagai Tamu'));
      await settle(tester);

      expect(env.auth.guestCalls, 1);
      expect(env.api.calls, contains('syncLogin:Tamu:'));
      expect(find.text('Lewati'), findsOneWidget); // onboarding pertama kali
    });

    testWidgets('LG03 gagal sinkron backend tidak menggagalkan login', (tester) async {
      final env = TestEnv(api: FakeApiRepository()..failSync = true);
      await env.pumpApp(tester);

      await tester.tap(find.text('Lanjutkan sebagai Tamu'));
      await settle(tester);

      expect(find.text('Lewati'), findsOneWidget);
    });

    testWidgets('LG04 gagal login Tamu menampilkan pesan dan tetap di halaman login', (tester) async {
      final env = TestEnv(auth: FakeAuthService()..failGuest = true);
      await env.pumpApp(tester);

      await tester.tap(find.text('Lanjutkan sebagai Tamu'));
      await settle(tester);

      expect(find.text('Gagal masuk sebagai tamu, coba lagi.'), findsOneWidget);
      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
    });

    testWidgets('LG05 login Google berhasil menyinkronkan nama dan email', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);

      await tester.tap(find.text('Masuk dengan Google'));
      await settle(tester);

      expect(env.auth.googleCalls, 1);
      expect(env.api.calls, contains('syncLogin:Budi Google:budi@example.com'));
    });

    testWidgets('LG06 login Google dibatalkan menampilkan pesan dari Firebase', (tester) async {
      final env = TestEnv(auth: FakeAuthService()..failGoogle = true);
      await env.pumpApp(tester);

      await tester.tap(find.text('Masuk dengan Google'));
      await settle(tester);

      expect(find.text('Login Google dibatalkan pengguna.'), findsOneWidget);
    });
  });

  group('OnboardingPage', () {
    Future<bool> pumpOnboarding(WidgetTester tester, {required void Function() onFinished}) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MaterialApp(home: OnboardingPage(onFinished: onFinished)));
      await tester.pump();
      return true;
    }

    testWidgets('OB01 slide pertama tampil dengan tombol Lanjut dan Lewati', (tester) async {
      await pumpOnboarding(tester, onFinished: () {});

      expect(find.text('Pindai teks apa saja'), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);
      expect(find.text('Lewati'), findsOneWidget);
    });

    testWidgets('OB02 Lanjut berpindah slide dan tombol terakhir menjadi Mulai', (tester) async {
      await pumpOnboarding(tester, onFinished: () {});

      await tester.tap(find.text('Lanjut'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Perbesar atau dengarkan'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Semua tersimpan rapi'), findsOneWidget);
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.text('Lanjut'), findsNothing);
    });

    testWidgets('OB03 Mulai menyimpan status selesai dan memanggil onFinished', (tester) async {
      var selesai = 0;
      await pumpOnboarding(tester, onFinished: () => selesai++);
      expect(await OnboardingPage.hasCompleted(), isFalse);

      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Lanjut'));
        await tester.pump(const Duration(milliseconds: 600));
      }
      await tester.tap(find.text('Mulai'));
      await tester.pump();
      await tester.pump();

      expect(selesai, 1);
      expect(await OnboardingPage.hasCompleted(), isTrue);
    });

    testWidgets('OB04 Lewati langsung menyelesaikan onboarding', (tester) async {
      var selesai = 0;
      await pumpOnboarding(tester, onFinished: () => selesai++);

      await tester.tap(find.text('Lewati'));
      await tester.pump();
      await tester.pump();

      expect(selesai, 1);
      expect(await OnboardingPage.hasCompleted(), isTrue);
    });
  });

  group('AuthGate', () {
    testWidgets('AG01 belum login -> halaman login', (tester) async {
      await TestEnv().pumpApp(tester);

      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
    });

    testWidgets('AG02 sudah login tetapi belum onboarding -> onboarding', (tester) async {
      final env = TestEnv(auth: FakeAuthService(initial: FakeUser(isAnonymous: true)));
      await env.pumpApp(tester);

      expect(find.text('Pindai teks apa saja'), findsOneWidget);
    });

    testWidgets('AG03 sudah login dan onboarding selesai -> MainShell', (tester) async {
      final env = TestEnv(auth: FakeAuthService(initial: FakeUser(isAnonymous: true)));
      await env.pumpApp(tester, prefs: prefsSelesai);

      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('AG04 logout dari dalam aplikasi mengembalikan ke halaman login', (tester) async {
      final env = TestEnv(auth: FakeAuthService(initial: FakeUser(isAnonymous: true)));
      await env.pumpApp(tester, prefs: prefsSelesai);

      env.auth.emit(null);
      await settle(tester);

      expect(find.text('Lanjutkan sebagai Tamu'), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);
    });
  });
}
