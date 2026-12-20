import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.message, this.statusCode, [this.body = const {}]);
  final String message;
  final int statusCode;
  final Map<String, dynamic> body;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  static const baseUrl = 'https://api-jagara.rayakanmomen.com/api/v1';
  static final StreamController<void> sessionExpired =
      StreamController<void>.broadcast();
  static const _storage = FlutterSecureStorage();
  final http.Client _client;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool authenticated = true,
  }) => _request('GET', path, query: query, authenticated: authenticated);

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool authenticated = false,
  }) => _request('POST', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body, {
    bool authenticated = true,
  }) => _request('PUT', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) => _request('DELETE', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (authenticated) {
      final token = await _storage.read(key: 'jagara_access_token');
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    try {
      final request = http.Request(
        method,
        Uri.parse('$baseUrl$path').replace(queryParameters: query),
      )..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .timeout(const Duration(seconds: 25));
      final responseBytes = await response.stream
          .toBytes()
          .timeout(const Duration(seconds: 25));
      final decoded = responseBytes.isEmpty
          ? <String, dynamic>{}
          : await compute(_decodeJsonBytes, responseBytes);
      return _decodeStatus(response.statusCode, decoded, authenticated);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Tidak dapat terhubung ke server JAGARA.', 0);
    }
  }

  Future<Map<String, dynamic>> upload(
    String path, {
    required String fileName,
    required Uint8List bytes,
    String fieldName = 'file',
    Map<String, String> fields = const {},
  }) async {
    final token = await _storage.read(key: 'jagara_access_token');
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes(fieldName, bytes, filename: fileName),
      );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    try {
      final sent = await _client
          .send(request)
          .timeout(const Duration(seconds: 60));
      final body = await sent.stream.toBytes().timeout(
        const Duration(seconds: 60),
      );
      final decoded = body.isEmpty
          ? <String, dynamic>{}
          : await compute(_decodeJsonBytes, body);
      return _decodeStatus(sent.statusCode, decoded, true);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Tidak dapat mengunggah ke server JAGARA.', 0);
    }
  }

  Future<Map<String, dynamic>> _decodeStatus(
    int statusCode,
    Map<String, dynamic> decoded,
    bool authenticated,
  ) async {
    if (statusCode < 200 || statusCode >= 300) {
      if (statusCode == 401 && authenticated) {
        await clearToken();
        sessionExpired.add(null);
      }
      var message =
          decoded['message']?.toString() ??
          'Permintaan gagal ($statusCode).';
      final errors = decoded['errors'];
      if (errors is Map) {
        final details = errors.entries
            .map(
              (entry) =>
                  '${entry.key}: ${(entry.value is List ? (entry.value as List).join(', ') : entry.value)}',
            )
            .join('\n');
        if (details.isNotEmpty) message = '$message\n$details';
      }
      throw ApiException(message, statusCode, decoded);
    }
    return decoded;
  }

  static Map<String, dynamic>? dataOf(Map<String, dynamic>? envelope) {
    if (envelope == null) return null;
    final data = envelope['data'];
    if (envelope.containsKey('data') && data == null) return null;
    return data is Map<String, dynamic> ? data : envelope;
  }

  static List<dynamic> listOf(Map<String, dynamic>? envelope) {
    if (envelope == null) return const [];
    final data = envelope['data'];
    if (data is List) return data;
    if (data is Map) {
      for (final key in [
        'items',
        'data',
        'results',
        'communities',
        'contacts',
        'emergency_contacts',
        'earthquakes',
        'activities',
        'reports',
        'sos',
        'requests',
        'join_requests',
        'roster',
        'facilities',
        'hospitals',
      ]) {
        if (data[key] is List) return data[key] as List;
      }
    }
    for (final key in ['items', 'results']) {
      if (envelope[key] is List) return envelope[key] as List;
    }
    return const [];
  }

  Future<void> saveToken(String token) =>
      _storage.write(key: 'jagara_access_token', value: token);
  Future<bool> hasToken() async =>
      (await _storage.read(key: 'jagara_access_token')) != null;
  Future<void> clearToken() => _storage.delete(key: 'jagara_access_token');
}

Map<String, dynamic> _decodeJsonBytes(Uint8List body) {
  final decoded = jsonDecode(utf8.decode(body));
  if (decoded is Map<String, dynamic>) return decoded;
  throw const FormatException('Respons API bukan objek JSON.');
}
