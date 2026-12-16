import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/api_client.dart';

import '../../support/fake_api_client.dart';

void main() {
  late FakeApiClient client;
  late ApiRepository repo;

  setUp(() {
    client = FakeApiClient();
    repo = ApiRepository(client: client);
  });

  test('syncLogin mengirim username dan email', () async {
    await repo.syncLogin(username: 'Budi', email: 'b@x.id');
    final c = client.calls.single;
    expect((c.method, c.path), ('POST', 'auth/login'));
    expect(c.body, {'username': 'Budi', 'email': 'b@x.id'});
  });

  test('syncLogin tanpa email mengirim email null', () async {
    await repo.syncLogin(username: 'Tamu');
    expect(client.calls.single.body, {'username': 'Tamu', 'email': null});
  });

  test('fetchHistory memetakan daftar', () async {
    client.responses['GET history'] = [
      {
        'id_history': 1,
        'id_user': 2,
        'waktu_scan': '2025-01-01T00:00:00Z',
        'type': 'zoom',
        'teks_hasil': 'a',
        'gambar': null,
      },
    ];
    final list = await repo.fetchHistory();
    expect(list, hasLength(1));
    expect(list.first.teksHasil, 'a');
  });

  test('fetchHistory daftar kosong', () async {
    client.responses['GET history'] = [];
    expect(await repo.fetchHistory(), isEmpty);
  });

  test('addHistory mengirim field sesuai kontrak API', () async {
    await repo.addHistory(type: 'tts', teksHasil: 'halo', gambar: 'b64');
    final c = client.calls.single;
    expect((c.method, c.path), ('POST', 'history'));
    expect(c.body, {'type': 'tts', 'teks_hasil': 'halo', 'gambar': 'b64'});
  });

  test('deleteHistory memanggil DELETE history/{id}', () async {
    await repo.deleteHistory(42);
    final c = client.calls.single;
    expect((c.method, c.path), ('DELETE', 'history/42'));
  });

  test('fetchUserSetting memetakan respons', () async {
    client.responses['GET user-setting'] = {'bahasa': 'en', 'kecepatan_suara': '0.9'};
    final s = await repo.fetchUserSetting();
    expect(s.bahasa, 'en');
    expect(s.kecepatanSuara, 0.9);
  });

  test('updateUserSetting mengirim kedua field', () async {
    await repo.updateUserSetting(bahasa: 'en', kecepatanSuara: 0.7);
    final c = client.calls.single;
    expect((c.method, c.path), ('PUT', 'user-setting'));
    expect(c.body, {'bahasa': 'en', 'kecepatan_suara': 0.7});
  });

  test('updateUserSetting membuang field null', () async {
    await repo.updateUserSetting(bahasa: 'id');
    expect(client.calls.last.body, {'bahasa': 'id'});
    await repo.updateUserSetting(kecepatanSuara: 1.0);
    expect(client.calls.last.body, {'kecepatan_suara': 1.0});
    await repo.updateUserSetting();
    expect(client.calls.last.body, isEmpty);
  });

  test('fetchKonten memetakan daftar', () async {
    client.responses['GET konten'] = [
      {'id_konten': 1, 'judul': 'A', 'deskripsi': 'B', 'video': 'C'},
    ];
    final list = await repo.fetchKonten();
    expect(list.single.judul, 'A');
  });

  test('logActivity mengirim jenis_aktivitas', () async {
    await repo.logActivity('ocr');
    final c = client.calls.single;
    expect((c.method, c.path), ('POST', 'usage-log'));
    expect(c.body, {'jenis_aktivitas': 'ocr'});
  });

  test('error dari client diteruskan', () async {
    client.error = ApiException(401, 'x');
    expect(repo.fetchHistory(), throwsA(isA<ApiException>()));
  });
}
