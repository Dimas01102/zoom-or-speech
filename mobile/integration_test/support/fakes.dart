// Tiruan dan helper bersama untuk test case per fitur.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart' show XFile;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/data/models/history_entry.dart';
import 'package:mobile/data/models/konten.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/auth_service.dart';
import 'package:mobile/data/services/camera_service.dart';
import 'package:mobile/data/services/image_codec_service.dart';
import 'package:mobile/data/services/ocr_service.dart';
import 'package:mobile/data/services/tts_service.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/output/pages/tts_result_page.dart';
import 'package:mobile/features/output/pages/zoom_result_page.dart';
import 'package:mobile/features/output/providers/tts_provider.dart';
import 'package:mobile/features/scan/pages/camera_permission_page.dart';
import 'package:mobile/features/scan/pages/scan_page.dart';
import 'package:mobile/features/scan/providers/scan_provider.dart';
import 'package:mobile/features/tutorial/pages/tutorial_detail_page.dart';
import 'package:mobile/main.dart';
import 'package:mobile/shared/main_nav_bar.dart';
import 'package:mobile/shared/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pngUji = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC';
const teksUji = 'Minum obat tiga kali sehari';

// ---------------------------------------------------------------- tiruan

class FakeUser extends Fake implements User {
  FakeUser({required this.uid, required this.isAnonymous, this.displayName, this.email});
  @override
  final String uid;
  @override
  final bool isAnonymous;
  @override
  final String? displayName;
  @override
  final String? email;
}

class FakeCredential extends Fake implements UserCredential {
  FakeCredential(this.user);
  @override
  final User? user;
}

class FakeAuth extends AuthService {
  final _perubahan = StreamController<User?>.broadcast();
  User? _user;
  bool batalkanGoogle = false;

  @override
  Stream<User?> get authStateChanges async* {
    yield _user;
    yield* _perubahan.stream;
  }

  @override
  User? get currentUser => _user;

  UserCredential _masuk(User? user) {
    _user = user;
    _perubahan.add(user);
    return FakeCredential(user);
  }

  @override
  Future<UserCredential> signInWithGoogle() async {
    if (batalkanGoogle) {
      throw FirebaseAuthException(code: 'google-sign-in-failed', message: 'Login Google dibatalkan pengguna.');
    }
    return _masuk(FakeUser(uid: 'g-1', isAnonymous: false, displayName: 'Budi', email: 'budi@contoh.com'));
  }

  @override
  Future<UserCredential> signInAsGuest() async => _masuk(FakeUser(uid: 'tamu-1', isAnonymous: true));

  @override
  Future<void> signOut() async => _masuk(null);
}

class FakeApi extends ApiRepository {
  final logins = <(String, String?)>[];
  final history = <HistoryEntry>[];
  final aktivitas = <String>[];
  var setting = UserSetting.defaultValue;
  var gagalLogin = false;
  var gagalHistory = false;
  var gagalKonten = false;
  var kontenKosong = false;
  Completer<void>? tahanLogin;
  Completer<void>? tahanSetting;
  var _id = 100;
  var jumlahAmbilKonten = 0;

  void isiHistory() {
    history.addAll([
      HistoryEntry(id: 1, idUser: 1, waktuScan: DateTime(2026, 12, 1), type: 'zoom', teksHasil: 'Resep dokter'),
      HistoryEntry(id: 2, idUser: 1, waktuScan: DateTime(2026, 12, 2), type: 'tts', teksHasil: 'Label obat'),
    ]);
  }

  @override
  Future<void> syncLogin({required String username, String? email}) async {
    await tahanLogin?.future;
    if (gagalLogin) throw TimeoutException('server mati');
    logins.add((username, email));
  }

  @override
  Future<List<HistoryEntry>> fetchHistory() async {
    if (gagalHistory) throw TimeoutException('server mati');
    return List.of(history);
  }

  @override
  Future<void> addHistory({required String type, required String teksHasil, String? gambar}) async {
    history.add(
      HistoryEntry(id: _id++, idUser: 1, waktuScan: DateTime.now(), type: type, teksHasil: teksHasil, gambar: gambar),
    );
  }

  @override
  Future<void> deleteHistory(int id) async => history.removeWhere((e) => e.id == id);

  @override
  Future<UserSetting> fetchUserSetting() async {
    final lama = setting; // nilai saat permintaan dikirim
    await tahanSetting?.future;
    return lama;
  }

  @override
  Future<void> updateUserSetting({String? bahasa, double? kecepatanSuara}) async {
    setting = setting.copyWith(bahasa: bahasa, kecepatanSuara: kecepatanSuara);
  }

  @override
  Future<List<Konten>> fetchKonten() async {
    jumlahAmbilKonten++;
    if (gagalKonten) throw TimeoutException('server mati');
    if (kontenKosong) return [];
    return const [
      Konten(
        id: 1,
        judul: 'Cara Memindai',
        deskripsi: 'Pengantar singkat.\n\n# Langkah\n1. Buka kamera | Tekan tombol kamera',
        video: '',
        judulEn: 'How to Scan',
        deskripsiEn: 'Short intro.\n\n# Steps\n1. Open camera | Press the camera button',
      ),
    ];
  }

  @override
  Future<void> logActivity(String jenisAktivitas) async => aktivitas.add(jenisAktivitas);
}

class FakeTts extends TtsService {
  final diucapkan = <String>[];
  double rate = 0.5;
  String bahasa = '';
  int jumlahStop = 0;
  void Function()? _mulai;

  @override
  set onStart(void Function() callback) => _mulai = callback;
  @override
  set onComplete(void Function() callback) {}

  @override
  Future<void> speak(String text) async {
    diucapkan.add(text);
    _mulai?.call();
  }

  @override
  Future<void> setLanguage(String languageCode) async => bahasa = languageCode;
  @override
  Future<void> setSpeechRate(double r) async => rate = r;
  @override
  Future<void> stop() async => jumlahStop++;
  @override
  Future<void> pause() async {}
}

class FakeCamera extends CameraService {
  FakeCamera(this.path);
  final String path;
  var _torch = false;

  @override
  bool get isTorchOn => _torch;
  @override
  Future<void> initialize() async {}
  @override
  Future<void> toggleTorch() async => _torch = !_torch;
  @override
  Future<void> turnTorchOff() async => _torch = false;
  @override
  Future<XFile> takePicture() async => XFile(path);
  @override
  Future<void> dispose() async {}
}

class FakeOcr extends OcrService {
  String hasil = teksUji;

  @override
  Future<String> recognizeFromFile(String imagePath, {double? viewportAspect, double? focusX, double? focusY}) async =>
      hasil;
  @override
  Future<void> dispose() async {}
}

class FakeCodec extends ImageCodecService {
  @override
  Future<String> compressToBase64(String filePath, {int maxWidth = 480, int quality = 50}) async => pngUji;
}

class Dunia {
  Dunia() {
    final foto = File('${Directory.systemTemp.path}/jelas_uji.png')..writeAsBytesSync(base64Decode(pngUji));
    camera = FakeCamera(foto.path);
  }
  final auth = FakeAuth();
  final api = FakeApi();
  final tts = FakeTts();
  final ocr = FakeOcr();
  late final FakeCamera camera;

  Widget get app => ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      apiRepositoryProvider.overrideWithValue(api),
      ttsServiceProvider.overrideWithValue(tts),
      cameraServiceProvider.overrideWithValue(camera),
      ocrServiceProvider.overrideWithValue(ocr),
      imageCodecServiceProvider.overrideWithValue(FakeCodec()),
    ],
    child: const JelasApp(),
  );
}

// ---------------------------------------------------------------- helper

Future<void> tunggu(WidgetTester tester, Finder finder, {bool hilang = false}) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isEmpty == hilang) return;
  }
  throw TestFailure('${hilang ? 'Masih ada' : 'Tidak muncul'}: $finder');
}

Future<void> jeda(WidgetTester tester, [int ms = 800]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tekan(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await jeda(tester);
}

Finder tab(String label) => find.descendant(of: find.byType(MainBottomBar), matching: find.text(label));

int tabAktif(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(JelasApp))).read(mainTabProvider);

Future<void> mulai(WidgetTester tester, Dunia d, {bool onboarding = true, bool tur = true}) async {
  SharedPreferences.setMockInitialValues({'onboarding_completed': onboarding, 'feature_tour_completed': tur});
  await tester.pumpWidget(d.app);
  await jeda(tester);
}

Future<void> login(WidgetTester tester, {required bool tamu}) async {
  await tekan(tester, find.text(tamu ? 'Lanjutkan sebagai Tamu' : 'Masuk dengan Google'));
}

Future<void> bukaScan(WidgetTester tester) async {
  unawaited(
    Navigator.of(tester.element(find.byType(MainShell))).push(MaterialPageRoute(builder: (_) => const ScanPage())),
  );
  await jeda(tester);
}

Future<void> foto(WidgetTester tester) =>
    tekan(tester, find.descendant(of: find.byType(ScanPage), matching: find.byIcon(Icons.camera_alt)));

Future<void> kembali(WidgetTester tester) async {
  await tester.pageBack();
  await jeda(tester);
}

/// Satu test case yang dijalankan dua kali: akhiran -T (Tamu) dan -G (Google).
void kasusSemuaAkun(String id, String judul, Future<void> Function(WidgetTester tester, bool tamu) isi) {
  for (final tamu in [true, false]) {
    testWidgets('$id-${tamu ? 'T' : 'G'} [${tamu ? 'Tamu' : 'Google'}] $judul', (tester) => isi(tester, tamu));
  }
}

/// Menyiapkan aplikasi yang sudah login dan berada di Beranda.
Future<Dunia> masukBeranda(WidgetTester tester, bool tamu, [Dunia? dunia]) async {
  final d = dunia ?? Dunia();
  await mulai(tester, d);
  await login(tester, tamu: tamu);
  return d;
}
