import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/api_client.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/history/providers/history_provider.dart';

import '../../support/fake_api_client.dart';

Map<String, dynamic> _row(int id) => {
      'id_history': id,
      'id_user': 1,
      'waktu_scan': '2025-01-01T00:00:00Z',
      'type': 'zoom',
      'teks_hasil': 'teks $id',
      'gambar': null,
    };

void main() {
  late FakeApiClient client;

  ProviderContainer make() {
    // Riverpod 3 mencoba ulang provider yang gagal secara otomatis; dimatikan
    // agar error langsung muncul di test.
    final c = ProviderContainer(retry: (retryCount, error) => null, overrides: [
      authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
      apiRepositoryProvider.overrideWithValue(ApiRepository(client: client)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => client = FakeApiClient());

  test('historyListProvider mengambil daftar dari API', () async {
    client.responses['GET history'] = [_row(1), _row(2)];
    final list = await make().read(historyListProvider.future);
    expect(list.map((e) => e.teksHasil), ['teks 1', 'teks 2']);
  });

  test('invalidate memicu fetch ulang', () async {
    client.responses['GET history'] = [_row(1)];
    final c = make();
    await c.read(historyListProvider.future);
    client.responses['GET history'] = [_row(1), _row(2), _row(3)];
    c.invalidate(historyListProvider);
    final list = await c.read(historyListProvider.future);
    expect(list, hasLength(3));
    expect(client.calls.where((e) => e.path == 'history'), hasLength(2));
  });

  test('error API muncul sebagai AsyncError', () async {
    client.error = ApiException(500, 'x');
    final c = make();
    await expectLater(c.read(historyListProvider.future), throwsA(isA<ApiException>()));
  });
}