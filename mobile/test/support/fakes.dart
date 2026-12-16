// (fake) untuk test widget tanpa Firebase, tanpa jaringan, tanpa mesin TTS.
import 'dart:async';

import 'package:camera/camera.dart' show CameraController, XFile;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Riverpod 3.x tidak lagi mengekspor `Override` dari flutter_riverpod.dart.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/data/models/history_entry.dart';
import 'package:mobile/data/models/konten.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/auth_service.dart';
import 'package:mobile/data/services/camera_service.dart';
import 'package:mobile/data/services/image_codec_service.dart';
import 'package:mobile/data/services/ocr_service.dart';
import 'package:mobile/data/services/tts_service.dart';
import 'package:mobile/data/services/tutorial_translator.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/output/providers/tts_provider.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const prefsSelesai = <String, Object>{
  'onboarding_completed': true,
  'feature_tour_completed': true,
};

/// 1x1 PNG valid (base64) untuk menguji tampilan gambar riwayat.
const png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

class FakeUser implements User {
  FakeUser({this.isAnonymous = false, this.uid = 'uid-uji', this.displayName, this.email});

  @override
  final bool isAnonymous;
  @override
  final String uid;
  @override
  final String? displayName;
  @override
  final String? email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCredential implements UserCredential {
  FakeCredential(this._user);
  final User? _user;

  @override
  User? get user => _user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuthService implements AuthService {
  FakeAuthService({User? initial}) : _current = initial;

  final _controller = StreamController<User?>.broadcast();
  User? _current;
  int guestCalls = 0;
  int googleCalls = 0;
  int signOutCalls = 0;
  bool failGuest = false;
  bool failGoogle = false;

  /// Pengguna hasil login Google. Null = login "berhasil" tetapi tanpa user.
  User? googleUser = FakeUser(uid: 'google-1', displayName: 'Budi Google', email: 'budi@example.com');

  /// Bila diisi, signInWithGoogle melempar objek ini.
  Object? googleError;

  /// Bila diisi, signInAsGuest melempar objek ini.
  Object? guestError;

  void emit(User? user) {
    _current = user;
    _controller.add(user);
  }

  @override
  Stream<User?> get authStateChanges async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  User? get currentUser => _current;

  @override
  bool get isGuest => _current != null && _current!.isAnonymous;

  @override
  Future<UserCredential> signInAsGuest() async {
    guestCalls++;
    if (failGuest) throw Exception('gagal tamu');
    if (guestError != null) throw guestError!;
    final u = FakeUser(isAnonymous: true, uid: 'tamu-1');
    emit(u);
    return FakeCredential(u);
  }

  @override
  Future<UserCredential> signInWithGoogle() async {
    googleCalls++;
    if (failGoogle) {
      throw FirebaseAuthException(code: 'google-sign-in-failed', message: 'Login Google dibatalkan pengguna.');
    }
    if (googleError != null) throw googleError!;
    final u = googleUser;
    if (u != null) emit(u);
    return FakeCredential(u);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }
}

/// FirebaseAuth palsu untuk menguji [AuthService] yang asli tanpa Firebase.
class FakeFirebaseAuth implements FirebaseAuth {
  FakeFirebaseAuth({User? user}) : _user = user;

  User? _user;
  int anonymousCalls = 0;
  final _controller = StreamController<User?>.broadcast();

  @override
  User? get currentUser => _user;

  @override
  Stream<User?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<UserCredential> signInAnonymously() async {
    anonymousCalls++;
    final u = FakeUser(isAnonymous: true, uid: 'anon-1');
    _user = u;
    _controller.add(u);
    return FakeCredential(u);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeApiRepository implements ApiRepository {
  FakeApiRepository({List<HistoryEntry>? history, List<Konten>? konten, UserSetting? setting})
      : history = history ?? [],
        konten = konten ?? [],
        setting = setting ?? UserSetting.defaultValue;

  List<HistoryEntry> history;
  List<Konten> konten;
  UserSetting setting;
  bool failHistory = false;
  bool failKonten = false;
  bool failSync = false;
  int fetchHistoryCount = 0;
  int fetchKontenCount = 0;
  final List<String> calls = [];

  @override
  Future<void> syncLogin({required String username, String? email}) async {
    calls.add('syncLogin:$username:${email ?? ''}');
    if (failSync) throw Exception('sync gagal');
  }

  @override
  Future<List<HistoryEntry>> fetchHistory() async {
    fetchHistoryCount++;
    if (failHistory) throw Exception('offline');
    return List.of(history);
  }

  @override
  Future<void> addHistory({required String type, required String teksHasil, String? gambar}) async {
    calls.add('addHistory:$type');
  }

  @override
  Future<void> deleteHistory(int id) async {
    calls.add('deleteHistory:$id');
    history.removeWhere((e) => e.id == id);
  }

  @override
  Future<UserSetting> fetchUserSetting() async => setting;

  @override
  Future<void> updateUserSetting({String? bahasa, double? kecepatanSuara}) async {
    setting = setting.copyWith(bahasa: bahasa, kecepatanSuara: kecepatanSuara);
    calls.add('updateUserSetting:${bahasa ?? '-'}:${kecepatanSuara ?? '-'}');
  }

  @override
  Future<List<Konten>> fetchKonten() async {
    fetchKontenCount++;
    if (failKonten) throw Exception('offline');
    return List.of(konten);
  }

  @override
  Future<void> logActivity(String jenisAktivitas) async {
    calls.add('logActivity:$jenisAktivitas');
  }
}

class FakeTtsService implements TtsService {
  final List<String> spoken = [];
  final List<String> languages = [];
  final List<double> rates = [];
  int stopCalls = 0;
  void Function()? onCompleteCb;
  void Function()? onStartCb;

  @override
  set onComplete(void Function() callback) => onCompleteCb = callback;

  @override
  set onStart(void Function() callback) => onStartCb = callback;

  @override
  Future<void> setLanguage(String languageCode) async => languages.add(languageCode);

  @override
  Future<void> setSpeechRate(double rate) async => rates.add(rate);

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
    onStartCb?.call();
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> dispose() async {}
}

/// Mesin FlutterTts palsu: mencatat perintah dan menyimpan handler agar bisa dipicu dari test.
class FakeFlutterTts implements FlutterTts {
  final List<String> calls = [];
  VoidCallback? completion;
  VoidCallback? start;

  /// Bila true, speak() langsung memicu handler mulai seperti mesin sungguhan.
  bool startOnSpeak = true;

  @override
  void setCompletionHandler(VoidCallback callback) => completion = callback;

  @override
  void setStartHandler(VoidCallback callback) => start = callback;

  @override
  Future<dynamic> setLanguage(String language) async => calls.add('lang:$language');

  @override
  Future<dynamic> setSpeechRate(double rate) async => calls.add('rate:$rate');

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    calls.add('speak:$text');
    if (startOnSpeak) start?.call();
  }

  @override
  Future<dynamic> pause() async => calls.add('pause');

  @override
  Future<dynamic> stop() async => calls.add('stop');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Kamera palsu: tanpa plugin kamera.
class FakeCameraService implements CameraService {
  final List<String> calls = [];
  bool initFails = false;
  Object? pictureError;
  bool _initialized = false;
  bool _torch = false;
  double _zoom = 1.0;

  /// Titik fokus terakhir (diatur oleh test atau oleh focusAndExposeAt).
  Offset? focus;

  @override
  double get minZoom => 0.5;

  @override
  double get maxZoom => 8.0;

  @override
  double get zoomLevel => _zoom;

  @override
  bool get isTorchOn => _torch;

  @override
  bool get isInitialized => _initialized;

  @override
  Offset? get recentFocusPoint => focus;

  @override
  CameraController? get controller => null;

  @override
  Future<void> initialize() async {
    calls.add('init');
    if (initFails) throw StateError('kamera gagal');
    _initialized = true;
  }

  @override
  Future<void> setZoom(double level) async {
    calls.add('zoom:$level');
    _zoom = level.clamp(minZoom, maxZoom).toDouble();
  }

  @override
  Future<void> toggleTorch() async {
    calls.add('torch');
    _torch = !_torch;
  }

  @override
  Future<void> turnTorchOff() async {
    calls.add('torchOff');
    _torch = false;
  }

  @override
  Future<void> focusAndExposeAt(Offset point) async {
    calls.add('focus');
    focus = point;
  }

  @override
  Future<XFile> takePicture() async {
    calls.add('take');
    if (pictureError != null) throw pictureError!;
    return XFile('/tmp/foto.jpg');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    _initialized = false;
  }
}

/// OCR palsu: subclass agar tidak memuat ML Kit (recognizer bersifat lazy).
class FakeOcrService extends OcrService {
  String text = 'hasil ocr';
  Object? error;
  final List<Map<String, Object?>> received = [];

  @override
  Future<String> recognizeFromFile(
    String imagePath, {
    double? viewportAspect,
    double? focusX,
    double? focusY,
  }) async {
    received.add({'path': imagePath, 'aspect': viewportAspect, 'fx': focusX, 'fy': focusY});
    if (error != null) throw error!;
    return text;
  }

  @override
  Future<void> dispose() async {}
}

/// Kompresi gambar palsu: tanpa membaca berkas.
class FakeImageCodecService extends ImageCodecService {
  Object? error;

  @override
  Future<String> compressToBase64(String filePath, {int maxWidth = 480, int quality = 50}) async {
    if (error != null) throw error!;
    return 'b64:$filePath';
  }
}

/// Penerjemah tutorial palsu: tanpa ML Kit.
class FakeTutorialTranslator extends TutorialTranslator {
  int calls = 0;

  @override
  Future<Konten> toEnglish(Konten k) async {
    calls++;
    return k.withText(judul: 'EN ${k.judul}', deskripsi: 'EN ${k.deskripsi}');
  }

  @override
  Future<void> dispose() async {}
}

/// Satu paket lingkungan uji.
class TestEnv {
  TestEnv({FakeApiRepository? api, FakeTtsService? tts, FakeAuthService? auth})
      : api = api ?? FakeApiRepository(),
        tts = tts ?? FakeTtsService(),
        auth = auth ?? FakeAuthService();

  final FakeApiRepository api;
  final FakeTtsService tts;
  final FakeAuthService auth;

  List<Override> get overrides => [
        apiRepositoryProvider.overrideWithValue(api),
        ttsServiceProvider.overrideWithValue(tts),
        authServiceProvider.overrideWithValue(auth),
      ];

  /// Menjalankan seluruh aplikasi (AuthGate) atau satu halaman saja ([home]).
  Future<void> pumpApp(WidgetTester tester, {Widget? home, Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: home == null ? const JelasApp() : MaterialApp(theme: AppTheme.light, home: home),
    ));
    await settle(tester);
  }

  ProviderContainer container(WidgetTester tester, Type rootWidget) =>
      ProviderScope.containerOf(tester.element(find.byType(rootWidget).first));
}

/// pumpAndSettle tidak selesai bila ada animasi terus-menerus (skeleton, loading), jadi pump manual.
Future<void> settle(WidgetTester tester, {int frames = 12, int ms = 100}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

HistoryEntry entri(int id, String type, String teks, {String? gambar, int idUser = 1}) => HistoryEntry(
      id: id,
      idUser: idUser,
      waktuScan: DateTime(2026, 12, 1, 9, 30),
      type: type,
      teksHasil: teks,
      gambar: gambar,
    );

Konten kontenUji(int id, String judul,
        {String deskripsi = 'Deskripsi singkat', String video = 'bukan-link', String? judulEn, String? deskripsiEn}) =>
    Konten(id: id, judul: judul, deskripsi: deskripsi, video: video, judulEn: judulEn, deskripsiEn: deskripsiEn);