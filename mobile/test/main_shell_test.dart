// Navigasi utama: bottom bar, pembatasan Riwayat untuk Tamu, tombol kamera, izin kamera.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/scan/pages/camera_permission_page.dart';
import 'package:mobile/shared/main_nav_bar.dart';
import 'package:mobile/shared/main_shell.dart';

import 'support/fakes.dart';

const _permChannel = MethodChannel('flutter.baseflow.com/permissions/methods');

/// Meniru plugin permission_handler. Status: 0 ditolak, 1 diizinkan, 4 ditolak permanen.
void _mockKamera(WidgetTester tester, {required int cek, int minta = 0, List<String>? log}) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_permChannel, (call) async {
    log?.add(call.method);
    switch (call.method) {
      case 'checkPermissionStatus':
        return cek;
      case 'requestPermissions':
        return {1: minta};
      case 'openAppSettings':
        return true;
    }
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_permChannel, null));
}

Finder _tab(String label) =>
    find.descendant(of: find.byType(MainBottomBar), matching: find.text(label));

void main() {
  Future<TestEnv> mulai(WidgetTester tester, {required bool tamu}) async {
    final env = TestEnv(auth: FakeAuthService(initial: FakeUser(isAnonymous: tamu, displayName: 'Budi')));
    await env.pumpApp(tester, prefs: prefsSelesai);
    return env;
  }

  int tab(TestEnv env, WidgetTester tester) => env.container(tester, MainShell).read(mainTabProvider);

  testWidgets('NV01 bottom bar memuat empat tab dan kamera', (tester) async {
    await mulai(tester, tamu: false);

    for (final label in ['Beranda', 'Riwayat', 'Tutorial', 'Pengaturan']) {
      expect(_tab(label), findsOneWidget, reason: label);
    }
    expect(find.byType(MainScanFab), findsOneWidget);
  });

  testWidgets('NV02 tab awal adalah Beranda', (tester) async {
    final env = await mulai(tester, tamu: false);

    expect(tab(env, tester), 0);
  });

  testWidgets('NV03 pengguna login dapat berpindah ke semua tab', (tester) async {
    final env = await mulai(tester, tamu: false);

    for (final entry in {'Riwayat': 1, 'Tutorial': 2, 'Pengaturan': 3, 'Beranda': 0}.entries) {
      await tester.tap(_tab(entry.key));
      await settle(tester, frames: 3);
      expect(tab(env, tester), entry.value, reason: entry.key);
    }
  });

  testWidgets('NV04 Tamu membuka Riwayat -> popup "Anda belum Login" dan tab tidak berpindah', (tester) async {
    final env = await mulai(tester, tamu: true);

    await tester.tap(_tab('Riwayat'));
    await settle(tester, frames: 3);

    expect(find.text('Anda belum Login'), findsOneWidget);
    expect(tab(env, tester), 0);
  });

  testWidgets('NV05 Tamu tetap dapat membuka Tutorial dan Pengaturan', (tester) async {
    final env = await mulai(tester, tamu: true);

    await tester.tap(_tab('Tutorial'));
    await settle(tester, frames: 3);
    expect(tab(env, tester), 2);

    await tester.tap(_tab('Pengaturan'));
    await settle(tester, frames: 3);
    expect(tab(env, tester), 3);
  });

  testWidgets('NV06 Beranda menampilkan judul, subjudul, dan kartu kamera', (tester) async {
    await mulai(tester, tamu: false);

    expect(find.text('Mau baca teks dengan cara apa?'), findsWidgets);
    expect(find.text('Pilih salah satu, lalu arahkan kamera ke teks yang mau dibaca.'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
  });

  testWidgets('NV07 kartu kamera di Beranda membuka halaman izin kamera', (tester) async {
    _mockKamera(tester, cek: 0);
    await mulai(tester, tamu: false);

    await tester.tap(find.text('Camera'));
    await settle(tester, frames: 5);

    expect(find.byType(CameraPermissionPage), findsOneWidget);
    expect(find.text('Izinkan Akses Kamera'), findsOneWidget);
  });

  testWidgets('NV08 tombol kamera tengah juga membuka halaman izin kamera', (tester) async {
    _mockKamera(tester, cek: 0);
    await mulai(tester, tamu: false);

    await tester.tap(find.byType(MainScanFab));
    await settle(tester, frames: 5);

    expect(find.byType(CameraPermissionPage), findsOneWidget);
  });

  testWidgets('NV09 izin ditolak -> pesan "Izin kamera dibutuhkan..."', (tester) async {
    _mockKamera(tester, cek: 0, minta: 0);
    await mulai(tester, tamu: false);
    await tester.tap(find.text('Camera'));
    await settle(tester, frames: 5);

    await tester.tap(find.text('Izinkan Akses'));
    await settle(tester, frames: 5);

    expect(find.text('Izin kamera dibutuhkan untuk memindai teks.'), findsOneWidget);
  });

  testWidgets('NV10 izin ditolak permanen -> pesan arahan dan membuka Pengaturan HP', (tester) async {
    final log = <String>[];
    _mockKamera(tester, cek: 0, minta: 4, log: log);
    await mulai(tester, tamu: false);
    await tester.tap(find.text('Camera'));
    await settle(tester, frames: 5);

    await tester.tap(find.text('Izinkan Akses'));
    await settle(tester, frames: 5);

    expect(find.textContaining('ditolak permanen'), findsOneWidget);
    expect(log, contains('openAppSettings'));
  });

  testWidgets('NV11 penjelasan izin kamera tampil', (tester) async {
    _mockKamera(tester, cek: 0);
    await mulai(tester, tamu: false);
    await tester.tap(find.text('Camera'));
    await settle(tester, frames: 5);

    expect(find.textContaining('butuh akses kamera'), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_outlined), findsWidgets);
  });
}
