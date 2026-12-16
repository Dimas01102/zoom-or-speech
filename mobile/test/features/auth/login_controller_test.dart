import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/api_client.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';

import '../../support/fake_api_client.dart';
import '../../support/fakes.dart';

void main() {
  late FakeAuthService auth;
  late FakeApiClient client;
  late LoginController controller;

  setUp(() {
    auth = FakeAuthService();
    client = FakeApiClient();
    controller = LoginController(auth, ApiRepository(client: client));
  });

  group('LoginState.copyWith', () {
    test('errorMessage direset null bila tidak diberikan', () {
      const s = LoginState(isLoading: true, errorMessage: 'x');
      expect(s.copyWith(isLoading: false).errorMessage, isNull);
    });

    test('isLoading dipertahankan bila tidak diberikan', () {
      expect(const LoginState(isLoading: true).copyWith().isLoading, isTrue);
    });
  });

  test('state awal', () {
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.errorMessage, isNull);
  });

  group('signInWithGoogle', () {
    test('sukses menyinkronkan displayName dan email', () async {
      auth.googleUser = FakeUser(displayName: 'Budi', email: 'b@x.id');
      await controller.signInWithGoogle();
      expect(controller.state.isLoading, isFalse);
      expect(controller.state.errorMessage, isNull);
      expect(client.calls.single.path, 'auth/login');
      expect(client.calls.single.body, {'username': 'Budi', 'email': 'b@x.id'});
    });

    test('tanpa displayName memakai Pengguna', () async {
      auth.googleUser = FakeUser(email: 'b@x.id');
      await controller.signInWithGoogle();
      expect(client.calls.single.body!['username'], 'Pengguna');
    });

    test('user null tidak memanggil backend', () async {
      auth.googleUser = null;
      await controller.signInWithGoogle();
      expect(client.calls, isEmpty);
      expect(controller.state.errorMessage, isNull);
    });

    test('gagal sync backend tidak menggagalkan login', () async {
      auth.googleUser = FakeUser(displayName: 'Budi');
      client.error = ApiException(500, 'x');
      await controller.signInWithGoogle();
      expect(controller.state.errorMessage, isNull);
      expect(controller.state.isLoading, isFalse);
    });

    test('FirebaseAuthException memakai pesannya', () async {
      auth.googleError = FirebaseAuthException(code: 'c', message: 'Dibatalkan');
      await controller.signInWithGoogle();
      expect(controller.state.errorMessage, 'Dibatalkan');
      expect(controller.state.isLoading, isFalse);
    });

    test('FirebaseAuthException tanpa pesan memakai pesan bawaan', () async {
      auth.googleError = FirebaseAuthException(code: 'c');
      await controller.signInWithGoogle();
      expect(controller.state.errorMessage, 'Gagal login dengan Google.');
    });

    test('error lain menghasilkan pesan umum', () async {
      auth.googleError = StateError('x');
      await controller.signInWithGoogle();
      expect(controller.state.errorMessage, 'Terjadi kesalahan, coba lagi.');
      expect(controller.state.isLoading, isFalse);
    });

    test('percobaan berikutnya menghapus pesan error lama', () async {
      auth.googleError = StateError('x');
      await controller.signInWithGoogle();
      auth.googleError = null;
      auth.googleUser = FakeUser(displayName: 'A');
      await controller.signInWithGoogle();
      expect(controller.state.errorMessage, isNull);
    });
  });

  group('continueAsGuest', () {
    test('sukses menyinkronkan username Tamu tanpa email', () async {
      await controller.continueAsGuest();
      expect(auth.guestCalls, 1);
      expect(client.calls.single.body, {'username': 'Tamu', 'email': null});
      expect(controller.state.errorMessage, isNull);
      expect(controller.state.isLoading, isFalse);
    });

    test('gagal login menghasilkan pesan error', () async {
      auth.guestError = StateError('x');
      await controller.continueAsGuest();
      expect(controller.state.errorMessage, 'Gagal masuk sebagai tamu, coba lagi.');
      expect(controller.state.isLoading, isFalse);
      expect(client.calls, isEmpty);
    });

    test('gagal sync tidak menggagalkan', () async {
      client.error = ApiException(500, 'x');
      await controller.continueAsGuest();
      expect(controller.state.errorMessage, isNull);
    });
  });
}
