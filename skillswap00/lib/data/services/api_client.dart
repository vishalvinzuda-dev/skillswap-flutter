import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int statusCode;

  const ApiException(this.message, [this.statusCode = 400]);

  @override
  String toString() => message;
}

class ApiClient {
  final String baseUrl;
  final http.Client _client;

  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? resolveDefaultBaseUrl(),
        _client = client ?? http.Client();

  static String resolveDefaultBaseUrl() {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost/skillswap_api';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2/skillswap_api';
    }
    return 'http://localhost/skillswap_api';
  }

  Uri _buildUri(String path, [Map<String, dynamic>? query]) {
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final raw = '$baseUrl/$cleanPath';
    final uri = Uri.parse(raw);
    if (query == null || query.isEmpty) return uri;

    final merged = Map<String, String>.from(uri.queryParameters);
    query.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        merged[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: merged);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final uri = _buildUri(path, query);
    final res = await _client.get(uri, headers: {'Accept': 'application/json'});
    return _decodeResponse(res);
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path, query);
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: jsonEncode(body ?? const {}),
    );
    return _decodeResponse(res);
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path, query);
    final res = await _client.put(
      uri,
      headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: jsonEncode(body ?? const {}),
    );
    return _decodeResponse(res);
  }

  Future<dynamic> delete(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path, query);
    final res = await _client.delete(
      uri,
      headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeResponse(res);
  }

  dynamic _decodeResponse(http.Response res) {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        'Unexpected server response (${res.statusCode}). Ensure XAMPP Apache & MySQL are running.',
        res.statusCode,
      );
    }

    if (res.statusCode >= 400 || decoded['success'] != true) {
      final err = decoded['error']?.toString() ?? 'Request failed (${res.statusCode})';
      throw ApiException(err, res.statusCode);
    }
    return decoded['data'];
  }
}
