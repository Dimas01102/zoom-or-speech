import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/api_client.dart';

void main() {
  test('ApiException.toString memuat status dan body', () {
    expect(ApiException(422, '{"message":"x"}').toString(), 'ApiException(422): {"message":"x"}');
  });

  test('ApiException menyimpan statusCode dan body', () {
    final e = ApiException(500, 'err');
    expect(e.statusCode, 500);
    expect(e.body, 'err');
  });

  group('kApiBaseUrl', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    // Dilewati bila test dijalankan dengan --dart-define=API_BASE_URL=...
    final overridden = const String.fromEnvironment('API_BASE_URL').isNotEmpty;

    test('android emulator memakai 10.0.2.2', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(kApiBaseUrl, 'http://10.0.2.2:8000/api');
    }, skip: overridden);

    test('platform lain memakai localhost', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(kApiBaseUrl, 'http://localhost:8000/api');
    }, skip: overridden);
  });
}
