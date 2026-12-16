import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/data/services/api_client.dart';

void main() {
  late List<http.Request> seen;

  ApiClient clientWith(
    http.Response Function(http.Request) handler, {
    String? token = 'tok-123',
  }) {
    seen = [];
    return ApiClient(
      httpClient: MockClient((req) async {
        seen.add(req);
        return handler(req);
      }),
      tokenProvider: () async => token,
    );
  }

  test('GET: url, header Authorization dan hasil JSON', () async {
    final c = clientWith((_) => http.Response(jsonEncode([1, 2]), 200));
    final res = await c.get('history');
    expect(res, [1, 2]);
    final r = seen.single;
    expect(r.method, 'GET');
    expect(r.url.toString(), '$kApiBaseUrl/history');
    expect(r.headers['Authorization'], 'Bearer tok-123');
    expect(r.headers['Accept'], 'application/json');
    expect(r.headers['Content-Type'], contains('application/json'));
  });

  test('tanpa token tidak ada header Authorization', () async {
    final c = clientWith((_) => http.Response('{}', 200), token: null);
    await c.get('konten');
    expect(seen.single.headers.containsKey('Authorization'), isFalse);
  });

  test('POST mengirim body JSON', () async {
    final c = clientWith((_) => http.Response('{"ok":true}', 201));
    final res = await c.post('history', {'type': 'tts', 'teks_hasil': 'a'});
    expect(res, {'ok': true});
    final r = seen.single;
    expect(r.method, 'POST');
    expect(jsonDecode(r.body), {'type': 'tts', 'teks_hasil': 'a'});
  });

  test('PUT mengirim body JSON', () async {
    final c = clientWith((_) => http.Response('{}', 200));
    await c.put('user-setting', {'bahasa': 'en'});
    final r = seen.single;
    expect(r.method, 'PUT');
    expect(r.url.toString(), '$kApiBaseUrl/user-setting');
    expect(jsonDecode(r.body), {'bahasa': 'en'});
  });

  test('DELETE memanggil path yang benar', () async {
    final c = clientWith((_) => http.Response('', 204));
    final res = await c.delete('history/9');
    expect(res, isNull);
    expect(seen.single.method, 'DELETE');
    expect(seen.single.url.toString(), '$kApiBaseUrl/history/9');
  });

  test('body kosong pada 2xx menghasilkan null', () async {
    final c = clientWith((_) => http.Response('', 200));
    expect(await c.get('x'), isNull);
  });

  test('status non-2xx melempar ApiException dengan status dan body', () async {
    final c = clientWith((_) => http.Response('{"message":"Unauthenticated."}', 401));
    await expectLater(
      c.get('history'),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 401)
          .having((e) => e.body, 'body', contains('Unauthenticated'))),
    );
  });

  test('422 dan 500 juga melempar ApiException', () async {
    for (final code in [422, 500]) {
      final c = clientWith((_) => http.Response('err', code));
      await expectLater(c.post('x', {}), throwsA(isA<ApiException>()));
    }
  });
}
