// Halaman Pengaturan: bahasa, kecepatan suara (slider + preview), logout.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/features/settings/pages/settings_page.dart';

import 'support/fakes.dart';

TestEnv _env({UserSetting? setting}) => TestEnv(
      auth: FakeAuthService(initial: FakeUser(displayName: 'Budi')),
      api: FakeApiRepository(setting: setting),
    );

Future<void> _buka(WidgetTester tester, TestEnv env) =>
    env.pumpApp(tester, home: const SettingsPage(), prefs: prefsSelesai);

void main() {
  testWidgets('PG01 menampilkan bahasa, kecepatan suara, dan tombol keluar', (tester) async {
    await _buka(tester, _env());

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Bahasa'), findsOneWidget);
    expect(find.text('Indonesia'), findsOneWidget);
    expect(find.text('Inggris'), findsOneWidget);
    expect(find.text('Kecepatan Suara'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
  });

  testWidgets('PG02 kecepatan default 0.5 ditampilkan sebagai 1x', (tester) async {
    await _buka(tester, _env());

    expect(find.text('1x'), findsWidgets);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 2); // indeks pilihan "1x"
  });

  testWidgets('PG03 slider mengikuti nilai dari server (1.0 -> 2x)', (tester) async {
    await _buka(tester, _env(setting: const UserSetting(bahasa: 'id', kecepatanSuara: 1.0)));

    expect(tester.widget<Slider>(find.byType(Slider)).value, 5);
    expect(find.text('2x'), findsWidgets);
  });

  testWidgets('PG04 memilih Inggris menyimpan ke backend dan mengganti bahasa tampilan', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.tap(find.text('Inggris'));
    await settle(tester, frames: 5);

    expect(env.api.calls, contains('updateUserSetting:en:0.5'));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Voice Speed'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);
  });

  testWidgets('PG05 kembali ke Indonesia menyimpan pilihan', (tester) async {
    final env = _env(setting: const UserSetting(bahasa: 'en', kecepatanSuara: 0.5));
    await _buka(tester, env);

    await tester.tap(find.text('Indonesian'));
    await settle(tester, frames: 5);

    expect(env.api.calls, contains('updateUserSetting:id:0.5'));
    expect(find.text('Pengaturan'), findsOneWidget);
  });

  testWidgets('PG06 geser slider ke kiri menyimpan 0.25x (nilai 0.125) dan memutar contoh suara', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pump(const Duration(seconds: 1));

    expect(env.api.calls, contains('updateUserSetting:id:0.125'));
    expect(env.tts.rates, contains(0.125));
    expect(env.tts.spoken, contains('Halo, seperti inilah kecepatan saya membaca teks kamu.'));
    expect(env.tts.languages, contains('id-ID'));
  });

  testWidgets('PG07 geser slider ke kanan menyimpan 2x (nilai 1.0)', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.drag(find.byType(Slider), const Offset(1000, 0));
    await tester.pump(const Duration(seconds: 1));

    expect(env.api.calls, contains('updateUserSetting:id:1.0'));
  });

  testWidgets('PG08 contoh suara memakai bahasa Inggris bila pengaturan Inggris', (tester) async {
    final env = _env(setting: const UserSetting(bahasa: 'en', kecepatanSuara: 0.5));
    await _buka(tester, env);

    await tester.drag(find.byType(Slider), const Offset(1000, 0));
    await tester.pump(const Duration(seconds: 1));

    expect(env.tts.languages, contains('en-US'));
    expect(env.tts.spoken, contains('Hello, this is how fast I will read your text.'));
  });

  testWidgets('PG09 Keluar: dialog konfirmasi, Batal tidak keluar', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.tap(find.text('Keluar'));
    await settle(tester, frames: 3);
    expect(find.text('Yakin mau keluar dari akun ini?'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await settle(tester, frames: 3);

    expect(env.auth.signOutCalls, 0);
    expect(find.text('Yakin mau keluar dari akun ini?'), findsNothing);
  });

  testWidgets('PG10 Keluar: konfirmasi memanggil signOut', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.tap(find.text('Keluar'));
    await settle(tester, frames: 3);
    await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
    await settle(tester, frames: 3);

    expect(env.auth.signOutCalls, 1);
  });

  testWidgets('PG11 menutup halaman menghentikan contoh suara', (tester) async {
    final env = _env();
    await _buka(tester, env);
    final sebelum = env.tts.stopCalls;

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(env.tts.stopCalls, greaterThan(sebelum));
  });

  testWidgets('PG12 petunjuk contoh suara tampil', (tester) async {
    await _buka(tester, _env());

    expect(find.text('Geser slider untuk mendengar contoh suara di perangkat ini.'), findsOneWidget);
    expect(find.text('Mengatur kecepatan pembacaan teks di mode Suara.'), findsOneWidget);
  });
}
