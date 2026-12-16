// Pengganti widget_test.dart bawaan: memastikan aplikasi dapat dijalankan tanpa Firebase asli.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/pages/login_page.dart';

import 'support/fakes.dart';

/// Status login tidak pernah diketahui -> AuthGate tetap di layar pembuka.
class _AuthMenggantung extends FakeAuthService {
  @override
  Stream<User?> get authStateChanges => StreamController<User?>().stream;
}

class _AuthError extends FakeAuthService {
  @override
  Stream<User?> get authStateChanges => Stream<User?>.error(Exception('firebase gagal'));
}

void main() {
  testWidgets('BT01 aplikasi menampilkan halaman login saat belum masuk', (tester) async {
    await TestEnv().pumpApp(tester);

    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('BT02 MaterialApp berjudul JELAS tanpa banner debug', (tester) async {
    await TestEnv().pumpApp(tester);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'JELAS');
    expect(app.debugShowCheckedModeBanner, isFalse);
  });

  testWidgets('BT03 layar pembuka tampil selagi status login belum diketahui', (tester) async {
    await TestEnv(auth: _AuthMenggantung()).pumpApp(tester);

    expect(find.byType(LoginPage), findsNothing);
    expect(find.byIcon(Icons.camera_alt_outlined), findsOneWidget);
  });

  testWidgets('BT04 kesalahan Firebase ditampilkan di layar pembuka', (tester) async {
    await TestEnv(auth: _AuthError()).pumpApp(tester);

    expect(find.textContaining('firebase gagal'), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('BT05 aplikasi tidak melempar pengecualian saat dibuka dan ditutup', (tester) async {
    await TestEnv().pumpApp(tester);
    await tester.pumpWidget(const SizedBox());

    expect(tester.takeException(), isNull);
  });
}
