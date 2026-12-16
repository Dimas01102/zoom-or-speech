import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/auth_service.dart';

import '../../support/fakes.dart';

void main() {
  test('currentUser dan isGuest false saat belum login', () {
    final s = AuthService(firebaseAuth: FakeFirebaseAuth());
    expect(s.currentUser, isNull);
    expect(s.isGuest, isFalse);
  });

  test('isGuest true untuk pengguna anonim', () {
    final s = AuthService(firebaseAuth: FakeFirebaseAuth(user: FakeUser(isAnonymous: true)));
    expect(s.isGuest, isTrue);
  });

  test('isGuest false untuk pengguna Google', () {
    final s = AuthService(firebaseAuth: FakeFirebaseAuth(user: FakeUser(displayName: 'Budi')));
    expect(s.isGuest, isFalse);
    expect(s.currentUser!.displayName, 'Budi');
  });

  test('authStateChanges meneruskan stream FirebaseAuth', () async {
    final u = FakeUser(displayName: 'A');
    final s = AuthService(firebaseAuth: FakeFirebaseAuth(user: u));
    expect(await s.authStateChanges.first, same(u));
  });

  test('signInAsGuest memanggil signInAnonymously', () async {
    final fb = FakeFirebaseAuth();
    final s = AuthService(firebaseAuth: fb);
    final cred = await s.signInAsGuest();
    expect(fb.anonymousCalls, 1);
    expect(cred.user!.isAnonymous, isTrue);
    expect(s.isGuest, isTrue);
  });
}
