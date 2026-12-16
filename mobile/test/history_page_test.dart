// Halaman Riwayat: daftar, kosong, error, buka ulang, pilih & hapus, geser hapus, bahasa.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/features/history/pages/history_list_page.dart';
import 'package:mobile/features/output/pages/tts_result_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';

import 'support/fakes.dart';

TestEnv _env({UserSetting? setting}) => TestEnv(
      auth: FakeAuthService(initial: FakeUser(displayName: 'Budi', email: 'b@example.com')),
      api: FakeApiRepository(
        history: [
          entri(1, 'zoom', 'Resep nasi goreng'),
          entri(2, 'tts', 'Label obat batuk'),
          entri(3, 'zoom', 'Struk belanja'),
        ],
        setting: setting,
      ),
    );

Future<void> _buka(WidgetTester tester, TestEnv env) =>
    env.pumpApp(tester, home: const HistoryListPage(), prefs: prefsSelesai);

void main() {
  testWidgets('RH01 menampilkan semua riwayat dengan jenisnya', (tester) async {
    final env = _env();
    await _buka(tester, env);

    expect(find.text('Resep nasi goreng'), findsOneWidget);
    expect(find.text('Label obat batuk'), findsOneWidget);
    expect(find.textContaining('Zoom | '), findsNWidgets(2));
    expect(find.textContaining('Suara | '), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget); // judul halaman
  });

  testWidgets('RH02 ikon berbeda untuk Zoom dan Suara bila tanpa gambar', (tester) async {
    await _buka(tester, _env());

    expect(find.byIcon(Icons.search), findsNWidgets(2));
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
  });

  testWidgets('RH03 riwayat kosong menampilkan pesan', (tester) async {
    final env = TestEnv(auth: FakeAuthService(initial: FakeUser()));
    await _buka(tester, env);

    expect(find.text('Belum ada riwayat pemindaian.'), findsOneWidget);
  });

  testWidgets('RH04 gagal memuat -> pesan error dan tombol Coba lagi memuat ulang', (tester) async {
    final env = _env();
    env.api.failHistory = true;
    await _buka(tester, env);
    expect(find.text('Gagal memuat riwayat. Cek koneksi internet.'), findsOneWidget);

    env.api.failHistory = false;
    await tester.tap(find.text('Coba lagi'));
    await settle(tester);

    expect(find.text('Resep nasi goreng'), findsOneWidget);
    expect(env.api.fetchHistoryCount, 2);
  });

  testWidgets('RH05 teks kosong diganti penanda', (tester) async {
    final env = TestEnv(
      auth: FakeAuthService(initial: FakeUser()),
      api: FakeApiRepository(history: [entri(9, 'zoom', '')]),
    );
    await _buka(tester, env);

    expect(find.text('(Tidak ada teks)'), findsOneWidget);
  });

  testWidgets('RH06 gambar base64 valid ditampilkan, tidak valid memakai ikon cadangan', (tester) async {
    final env = TestEnv(
      auth: FakeAuthService(initial: FakeUser()),
      api: FakeApiRepository(history: [
        entri(1, 'zoom', 'punya gambar', gambar: png1x1),
        entri(2, 'zoom', 'gambar rusak', gambar: '###bukan-base64###'),
      ]),
    );
    await _buka(tester, env);

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
  });

  testWidgets('RH07 mengetuk riwayat Zoom membuka halaman hasil Zoom', (tester) async {
    await _buka(tester, _env());

    await tester.tap(find.text('Resep nasi goreng'));
    await settle(tester, frames: 6);

    expect(find.byType(ZoomResultPage), findsOneWidget);
    expect(find.text('Hasil Zoom'), findsOneWidget);
  });

  testWidgets('RH08 mengetuk riwayat Suara membuka halaman hasil Suara', (tester) async {
    await _buka(tester, _env());

    await tester.tap(find.text('Label obat batuk'));
    await settle(tester, frames: 6);

    expect(find.byType(TtsResultPage), findsOneWidget);
    expect(find.text('Hasil Suara'), findsOneWidget);
  });

  testWidgets('RH09 mode pilih: judul menghitung item dan tombol hapus aktif setelah memilih', (tester) async {
    await _buka(tester, _env());

    await tester.tap(find.byIcon(Icons.checklist));
    await settle(tester, frames: 3);
    expect(find.text('0 Pilih'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete_outline)).onPressed, isNull);

    await tester.tap(find.text('Resep nasi goreng'));
    await settle(tester, frames: 3);
    expect(find.text('1 Pilih'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete_outline)).onPressed, isNotNull);

    await tester.tap(find.text('Resep nasi goreng')); // batal pilih
    await settle(tester, frames: 3);
    expect(find.text('0 Pilih'), findsOneWidget);
  });

  testWidgets('RH10 tombol tutup keluar dari mode pilih', (tester) async {
    await _buka(tester, _env());
    await tester.tap(find.byIcon(Icons.checklist));
    await settle(tester, frames: 3);

    await tester.tap(find.byIcon(Icons.close));
    await settle(tester, frames: 3);

    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.byIcon(Icons.checklist), findsOneWidget);
  });

  testWidgets('RH11 hapus terpilih: dialog konfirmasi, Batal tidak menghapus', (tester) async {
    final env = _env();
    await _buka(tester, env);
    await tester.tap(find.byIcon(Icons.checklist));
    await settle(tester, frames: 3);
    await tester.tap(find.text('Resep nasi goreng'));
    await tester.tap(find.text('Struk belanja'));
    await settle(tester, frames: 3);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester, frames: 3);
    expect(find.text('Hapus riwayat?'), findsOneWidget);
    expect(find.text('Hapus 2 item terpilih? Tindakan ini tidak bisa dibatalkan.'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await settle(tester, frames: 3);

    expect(env.api.calls.where((c) => c.startsWith('deleteHistory')), isEmpty);
    expect(find.text('Resep nasi goreng'), findsOneWidget);
  });

  testWidgets('RH12 hapus terpilih: konfirmasi menghapus item dan memuat ulang daftar', (tester) async {
    final env = _env();
    await _buka(tester, env);
    await tester.tap(find.byIcon(Icons.checklist));
    await settle(tester, frames: 3);
    await tester.tap(find.text('Resep nasi goreng'));
    await tester.tap(find.text('Struk belanja'));
    await settle(tester, frames: 3);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester, frames: 3);

    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await settle(tester);

    expect(env.api.calls, containsAll(['deleteHistory:1', 'deleteHistory:3']));
    expect(find.text('Resep nasi goreng'), findsNothing);
    expect(find.text('Struk belanja'), findsNothing);
    expect(find.text('Label obat batuk'), findsOneWidget);
    expect(find.byIcon(Icons.checklist), findsOneWidget); // keluar dari mode pilih
  });

  testWidgets('RH13 geser ke kiri menghapus satu item setelah konfirmasi', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.drag(find.text('Label obat batuk'), const Offset(-600, 0));
    await settle(tester, frames: 5);
    expect(find.text('Hapus 1 item terpilih? Tindakan ini tidak bisa dibatalkan.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await settle(tester);

    expect(env.api.calls, contains('deleteHistory:2'));
    expect(find.text('Label obat batuk'), findsNothing);
  });

  testWidgets('RH14 geser lalu Batal tidak menghapus', (tester) async {
    final env = _env();
    await _buka(tester, env);

    await tester.drag(find.text('Label obat batuk'), const Offset(-600, 0));
    await settle(tester, frames: 5);
    await tester.tap(find.text('Batal'));
    await settle(tester, frames: 5);

    expect(env.api.calls.where((c) => c.startsWith('deleteHistory')), isEmpty);
    expect(find.text('Label obat batuk'), findsOneWidget);
  });

  testWidgets('RH15 teks halaman mengikuti bahasa Inggris dari pengaturan', (tester) async {
    final env = TestEnv(
      auth: FakeAuthService(initial: FakeUser()),
      api: FakeApiRepository(setting: const UserSetting(bahasa: 'en', kecepatanSuara: 0.5)),
    );
    await _buka(tester, env);

    expect(find.text('History'), findsOneWidget);
    expect(find.text('No scan history yet.'), findsOneWidget);
  });
}
