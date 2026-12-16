import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

/// Alamat API Laravel.
/// - Android emulator otomatis pakai 10.0.2.2
/// - HP fisik: jalankan `php artisan serve --host=0.0.0.0` lalu build dengan
///   `flutter run --dart-define=API_BASE_URL=http://IP_LAPTOP:8000/api`.
const String _kApiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

String get kApiBaseUrl {
  if (_kApiBaseUrlOverride.isNotEmpty) return _kApiBaseUrlOverride;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000/api';
  }
  return 'http://localhost:8000/api';
}

const _kTimeout = Duration(seconds: 10);

class ApiClient {
  /// [httpClient] dan [tokenProvider] bisa disuntik (dipakai test). Tanpa
  /// argumen, dipakai paket http dan token ID Firebase pengguna aktif.
  ApiClient({http.Client? httpClient, Future<String?> Function()? tokenProvider})
      : _http = httpClient,
        // ignore: prefer_initializing_formals
        _tokenProvider = tokenProvider;

  final http.Client? _http;
  final Future<String?> Function()? _tokenProvider;

  Future<http.Response> _send(Future<http.Response> Function(http.Client c) call) {
    final c = _http;
    if (c != null) return call(c);
    final temp = http.Client();
    return call(temp).whenComplete(temp.close);
  }

  Future<String?> _token() {
    final provider = _tokenProvider;
    if (provider != null) return provider();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Future.value(null);
    return user.getIdToken();
  }

  Future<Map<String, String>> _headers() async {
    final token = await _token();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<dynamic> get(String path) async {
    final headers = await _headers();
    final res = await _send((c) => c.get(Uri.parse('$kApiBaseUrl/$path'), headers: headers))
        .timeout(_kTimeout);
    return _handle(res);
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final headers = await _headers();
    final res = await _send((c) => c.post(
          Uri.parse('$kApiBaseUrl/$path'),
          headers: headers,
          body: jsonEncode(body),
        )).timeout(_kTimeout);
    return _handle(res);
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final headers = await _headers();
    final res = await _send((c) => c.put(
          Uri.parse('$kApiBaseUrl/$path'),
          headers: headers,
          body: jsonEncode(body),
        )).timeout(_kTimeout);
    return _handle(res);
  }

  Future<dynamic> delete(String path) async {
    final headers = await _headers();
    final res = await _send((c) => c.delete(Uri.parse('$kApiBaseUrl/$path'), headers: headers))
        .timeout(_kTimeout);
    return _handle(res);
  }

  dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    throw ApiException(res.statusCode, res.body);
  }
}

class ApiException implements Exception {
  ApiException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'ApiException($statusCode): $body';
}