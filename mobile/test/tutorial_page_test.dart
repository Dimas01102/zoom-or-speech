// Tab Tutorial: daftar konten dari backend, kosong, error, detail, bahasa Inggris.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';
import 'package:mobile/features/tutorial/pages/tutorial_list_page.dart';

import 'support/fakes.dart';

Future<void> _buka(WidgetTester tester, TestEnv env) =>
    env.pumpApp(tester, home: const TutorialListPage(), prefs: prefsSelesai);

TestEnv _env({FakeApiRepository? api}) => TestEnv(
      auth: FakeAuthService(initial: FakeUser(isAnonymous: true)),
      api: api,
    );

void main() {
  testWidgets('TT01 menampilkan judul dan deskripsi tiap konten', (tester) async {
    final env = _env(api: FakeApiRepository(konten: [
      kontenUji(1, 'Cara memindai teks', deskripsi: 'Arahkan kamera ke tulisan.'),
      kontenUji(2, 'Mode suara', deskripsi: 'Dengarkan teks dibacakan.'),
    ]));
    await _buka(tester, env);

    expect(find.text('Tutorial'), findsOneWidget);
    expect(find.text('Cara memindai teks'), findsOneWidget);
    expect(find.text('Arahkan kamera ke tulisan.'), findsOneWidget);
    expect(find.text('Mode suara'), findsOneWidget);
  });

  testWidgets('TT02 konten kosong menampilkan pesan', (tester) async {
    await _buka(tester, _env());

    expect(find.text('Belum ada konten tutorial.'), findsOneWidget);
  });

  testWidgets('TT03 gagal memuat -> pesan error, Coba lagi memuat ulang', (tester) async {
    final api = FakeApiRepository(konten: [kontenUji(1, 'Cara memindai teks')])..failKonten = true;
    final env = _env(api: api);
    await _buka(tester, env);
    expect(find.text('Gagal memuat konten tutorial. Cek koneksi internet.'), findsOneWidget);

    api.failKonten = false;
    await tester.tap(find.text('Coba lagi'));
    await settle(tester);

    expect(find.text('Cara memindai teks'), findsOneWidget);
    expect(api.fetchKontenCount, 2);
  });

  testWidgets('TT04 mengetuk konten membuka halaman detail', (tester) async {
    final env = _env(api: FakeApiRepository(konten: [kontenUji(1, 'Cara memindai teks')]));
    await _buka(tester, env);

    await tester.tap(find.text('Cara memindai teks'));
    await settle(tester, frames: 6);

    expect(find.byType(TutorialDetailPage), findsOneWidget);
    expect(find.text('Cara memindai teks'), findsWidgets);
  });

  testWidgets('TT05 kembali dari detail menampilkan daftar lagi', (tester) async {
    final env = _env(api: FakeApiRepository(konten: [kontenUji(1, 'Cara memindai teks')]));
    await _buka(tester, env);
    await tester.tap(find.text('Cara memindai teks'));
    await settle(tester, frames: 6);

    await tester.pageBack();
    await settle(tester, frames: 6);

    expect(find.byType(TutorialDetailPage), findsNothing);
    expect(find.byType(TutorialListPage), findsOneWidget);
  });

  testWidgets('TT06 bahasa Inggris memakai judul dan deskripsi dari server (judul_en)', (tester) async {
    final env = _env(
      api: FakeApiRepository(
        setting: const UserSetting(bahasa: 'en', kecepatanSuara: 0.5),
        konten: [
          kontenUji(1, 'Cara memindai teks',
              deskripsi: 'Arahkan kamera.', judulEn: 'How to scan text', deskripsiEn: 'Point the camera.'),
        ],
      ),
    );
    await _buka(tester, env);

    expect(find.text('How to scan text'), findsOneWidget);
    expect(find.text('Point the camera.'), findsOneWidget);
    expect(find.text('Cara memindai teks'), findsNothing);
    expect(find.text('No tutorial content yet.'), findsNothing);
  });

  testWidgets('TT07 judul tetap bahasa Indonesia saat pengaturan Indonesia', (tester) async {
    final env = _env(
      api: FakeApiRepository(konten: [
        kontenUji(1, 'Cara memindai teks', judulEn: 'How to scan text', deskripsiEn: 'Point the camera.'),
      ]),
    );
    await _buka(tester, env);

    expect(find.text('Cara memindai teks'), findsOneWidget);
    expect(find.text('How to scan text'), findsNothing);
  });

  testWidgets('TT08 daftar panjang dapat digulir ke konten terakhir', (tester) async {
    final env = _env(
      api: FakeApiRepository(konten: [for (var i = 1; i <= 15; i++) kontenUji(i, 'Konten nomor $i')]),
    );
    await _buka(tester, env);

    await tester.scrollUntilVisible(find.text('Konten nomor 15'), 400, scrollable: find.byType(Scrollable).first);

    expect(find.text('Konten nomor 15'), findsOneWidget);
  });
}
