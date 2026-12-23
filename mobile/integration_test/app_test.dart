import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/scan/pages/camera_permission_page.dart';
import 'package:mobile/features/scan/pages/scan_page.dart';
import 'package:mobile/features/settings/providers/settings_provider.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';
import 'package:mobile/firebase_options.dart';
import 'package:mobile/main.dart';
import 'package:mobile/shared/main_nav_bar.dart';
import 'package:mobile/shared/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _selesai = <String, Object>{'onboarding_completed': true, 'feature_tour_completed': true};

// helper
Future<void> tunggu(WidgetTester tester, Finder finder, {Duration batas = const Duration(seconds: 30)}) async {
  final akhir = DateTime.now().add(batas);
  while (DateTime.now().isBefore(akhir)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Tidak muncul dalam ${batas.inSeconds} detik: $finder');
}

/// Menunggu salah satu finder mengembalikan indeks yang muncul.
Future<int> tungguSalahSatu(
  WidgetTester tester,
  List<Finder> finders, {
  Duration batas = const Duration(seconds: 40),
}) async {
  final akhir = DateTime.now().add(batas);
  while (DateTime.now().isBefore(akhir)) {
    await tester.pump(const Duration(milliseconds: 250));
    for (var i = 0; i < finders.length; i++) {
      if (finders[i].evaluate().isNotEmpty) return i;
    }
  }
  throw TestFailure('Tidak satu pun finder muncul dalam ${batas.inSeconds} detik');
}

Future<void> santai(WidgetTester tester, [int ms = 600]) => tester.pump(Duration(milliseconds: ms));

Future<void> mulaiAplikasi(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  await tester.pumpWidget(const ProviderScope(child: JelasApp()));
  await santai(tester, 800);
}

Future<void> tutupAplikasi(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

/// Masuk sebagai Tamu langsung lewat SDK (tanpa memanggil backend /auth/login).
Future<void> masukTamu() async {
  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }
}

Future<void> keluar() => FirebaseAuth.instance.signOut();

Finder tabBar(String label) => find.descendant(of: find.byType(MainBottomBar), matching: find.text(label));

int tabAktif(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MainShell).first)).read(mainTabProvider);

/// Aplikasi sudah di MainShell dengan akun Tamu.
Future<void> bukaBeranda(WidgetTester tester) async {
  await masukTamu();
  await mulaiAplikasi(tester, prefs: _selesai);
  await tunggu(tester, find.byType(MainShell));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  });

  // login & onboarding
  testWidgets('IT01 halaman login tampil saat belum masuk', (tester) async {
    await keluar();
    await mulaiAplikasi(tester);
    await tunggu(tester, find.text('Lanjutkan sebagai Tamu'));

    expect(find.text('JELAS'), findsWidgets);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
  });

  testWidgets('IT02 login Tamu lewat tombol (satu-satunya yang menembak /auth/login) -> onboarding', (tester) async {
    await keluar();
    await mulaiAplikasi(tester);
    await tunggu(tester, find.text('Lanjutkan sebagai Tamu'));

    await tester.tap(find.text('Lanjutkan sebagai Tamu'));
    await tunggu(tester, find.text('Lewati'));

    expect(find.text('Pindai teks apa saja'), findsOneWidget);

    // Onboarding muncul sebelum /auth/login selesai. Tunggu sinkronisasinya
    // supaya tidak ada pekerjaan yang tertinggal saat test berakhir.
    final container = ProviderScope.containerOf(tester.element(find.byType(JelasApp)));
    final akhir = DateTime.now().add(const Duration(seconds: 20));
    while (container.read(loginControllerProvider).isLoading && DateTime.now().isBefore(akhir)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(container.read(loginControllerProvider).isLoading, isFalse);
  });

  testWidgets('IT03 onboarding: Lanjut, Lanjut, Mulai -> Beranda', (tester) async {
    await masukTamu();
    await mulaiAplikasi(tester, prefs: {'feature_tour_completed': true});
    await tunggu(tester, find.text('Lanjut'));

    await tester.tap(find.text('Lanjut'));
    await santai(tester);
    await tester.tap(find.text('Lanjut'));
    await santai(tester);
    expect(find.text('Mulai'), findsOneWidget);

    await tester.tap(find.text('Mulai'));
    await tunggu(tester, find.byType(MainShell));
    expect(tabAktif(tester), 0);
  });

  testWidgets('IT04 onboarding: Lewati langsung ke Beranda', (tester) async {
    await masukTamu();
    await mulaiAplikasi(tester, prefs: {'feature_tour_completed': true});
    await tunggu(tester, find.text('Lewati'));

    await tester.tap(find.text('Lewati'));
    await tunggu(tester, find.byType(MainShell));
  });

  // navigasi
  testWidgets('IT05 navigasi bottom bar: Tutorial, Pengaturan, Beranda (Tamu)', (tester) async {
    await bukaBeranda(tester);

    await tester.tap(tabBar('Tutorial'));
    await santai(tester);
    expect(tabAktif(tester), 2);

    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);
    expect(tabAktif(tester), 3);

    await tester.tap(tabBar('Beranda'));
    await santai(tester);
    expect(tabAktif(tester), 0);
  });

  testWidgets('IT06 Tamu membuka Riwayat -> popup "Anda belum Login", tab tidak berpindah', (tester) async {
    await bukaBeranda(tester);

    await tester.tap(tabBar('Riwayat'));
    await tunggu(tester, find.text('Anda belum Login'));

    expect(tabAktif(tester), 0);
  });

  testWidgets('IT07 Beranda: kartu kamera membuka halaman izin kamera atau halaman scan', (tester) async {
    await bukaBeranda(tester);
    expect(find.text('Pilih salah satu, lalu arahkan kamera ke teks yang mau dibaca.'), findsOneWidget);

    await tester.tap(find.text('Camera'));
    final hasil = await tungguSalahSatu(tester, [find.byType(CameraPermissionPage), find.byType(ScanPage)]);

    expect(hasil, anyOf(0, 1));
    // Jika izin sudah diberikan, ScanPage terbuka
    if (hasil == 1) {
      // ScanPage memakai IconButton sendiri, jadi tester.pageBack() tidak cocok.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await santai(tester, 1000);
    }
  });

  // tutorial
  testWidgets('IT08 tab Tutorial memuat dari backend, detail dapat dibuka dan ditutup', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Tutorial'));

    final hasil = await tungguSalahSatu(tester, [
      find.descendant(of: find.byType(ListView), matching: find.byType(ListTile)),
      find.text('Belum ada konten tutorial.'),
      find.text('Coba lagi'),
    ]);

    if (hasil == 2) {
      // Jika gagal memuat, coba lagi
      await tester.tap(find.text('Coba lagi'));
      await tungguSalahSatu(tester, [find.byType(ListTile), find.text('Belum ada konten tutorial.')]);
    }
    if (find.byType(ListTile).evaluate().isEmpty) {
      debugPrint('IT08: backend belum punya konten tutorial -> bagian detail dilewati.');
      return;
    }

    await tester.tap(find.byType(ListTile).first);
    await tunggu(tester, find.byType(TutorialDetailPage));

    await tester.pageBack();
    await santai(tester, 1000);
    expect(find.byType(TutorialDetailPage), findsNothing);
  });

  // pengaturan
  testWidgets('IT09 pengaturan menampilkan bahasa, kecepatan suara, dan tombol keluar', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);

    expect(find.text('Kecepatan Suara'), findsOneWidget);
    expect(find.text('Indonesia'), findsOneWidget);
    expect(find.text('Inggris'), findsOneWidget);
    expect(find.text('Geser slider untuk mendengar contoh suara di perangkat ini.'), findsOneWidget);
  });

  testWidgets('IT10 ganti bahasa ke English mengubah label menu, lalu dikembalikan', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);

    try {
      await tester.tap(find.text('Inggris'));
      await tunggu(tester, tabBar('Home'));
      expect(tabBar('History'), findsOneWidget);
      expect(tabBar('Settings'), findsOneWidget);
    } finally {
      if (find.text('Indonesian').evaluate().isNotEmpty) {
        await tester.tap(find.text('Indonesian'));
        await tunggu(tester, tabBar('Beranda'));
      }
    }
  });

  testWidgets('IT11 pilihan bahasa tersimpan di backend: tetap English setelah aplikasi dibuka ulang', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);

    try {
      await tester.tap(find.text('Inggris'));
      await tunggu(tester, tabBar('Home'));
      await santai(tester, 1500); // beri waktu PUT /user-setting selesai

      await tutupAplikasi(tester);
      await mulaiAplikasi(tester, prefs: _selesai);
      await tunggu(tester, find.byType(MainShell));

      await tunggu(tester, tabBar('Home')); // dimuat ulang dari backend
    } finally {
      await tutupAplikasi(tester);
      await mulaiAplikasi(tester, prefs: _selesai);
      await tunggu(tester, find.byType(MainShell));
      await santai(tester, 1500);
      await tester.tap(tabBar('Settings').evaluate().isNotEmpty ? tabBar('Settings') : tabBar('Pengaturan'));
      await santai(tester);
      if (find.text('Indonesian').evaluate().isNotEmpty) {
        await tester.tap(find.text('Indonesian'));
        await tunggu(tester, tabBar('Beranda'));
      }
    }
  });

  testWidgets('IT12 slider kecepatan suara berubah saat digeser', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);

    // Simpan nilai asli di server supaya bisa dikembalikan persis.
    var asli = 0.5;
    try {
      asli = (await ApiRepository().fetchUserSetting()).kecepatanSuara;
    } catch (e) {
      debugPrint('IT12: gagal membaca pengaturan server: $e');
    }

    final controller = ProviderScope.containerOf(tester.element(find.byType(MainShell)))
        .read(settingsControllerProvider.notifier);
    try {
      // Mulai dari 1x agar geser ke kiri pasti menurunkan nilai.
      await controller.setKecepatanSuara(0.5);
      await santai(tester);
      final awal = tester.widget<Slider>(find.byType(Slider)).value;

      await tester.drag(find.byType(Slider), const Offset(-400, 0));
      await santai(tester, 1500);
      expect(tester.widget<Slider>(find.byType(Slider)).value, lessThan(awal));
    } finally {
      await controller.setKecepatanSuara(asli);
      await santai(tester, 1000);
    }
  });

  testWidgets('IT13 keluar: Batal tetap di Pengaturan, konfirmasi kembali ke halaman login', (tester) async {
    await bukaBeranda(tester);
    await tester.tap(tabBar('Pengaturan'));
    await santai(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
    await tunggu(tester, find.text('Yakin mau keluar dari akun ini?'));
    await tester.tap(find.text('Batal'));
    await santai(tester);
    expect(find.text('Yakin mau keluar dari akun ini?'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
    await tunggu(tester, find.text('Yakin mau keluar dari akun ini?'));
    await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
    await tunggu(tester, find.text('Lanjutkan sebagai Tamu'));
    expect(find.byType(MainShell), findsNothing);
  });
}
