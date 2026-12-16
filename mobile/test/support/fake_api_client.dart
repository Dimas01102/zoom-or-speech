import 'package:mobile/data/services/api_client.dart';

/// ApiClient palsu: mencatat setiap panggilan dan mengembalikan respons yang
/// sudah disiapkan, tanpa jaringan dan tanpa Firebase.
class FakeApiClient extends ApiClient {
  final calls = <({String method, String path, Map<String, dynamic>? body})>[];
  final responses = <String, dynamic>{};
  Object? error;

  Future<dynamic> _handle(String method, String path, Map<String, dynamic>? body) async {
    calls.add((method: method, path: path, body: body));
    if (error != null) throw error!;
    return responses['$method $path'];
  }

  @override
  Future<dynamic> get(String path) => _handle('GET', path, null);

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) => _handle('POST', path, body);

  @override
  Future<dynamic> put(String path, Map<String, dynamic> body) => _handle('PUT', path, body);

  @override
  Future<dynamic> delete(String path) => _handle('DELETE', path, null);
}
