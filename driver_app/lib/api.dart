import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'i18n.dart';

class ApiException implements Exception {
  final String message;
  final int status;
  ApiException(this.message, this.status);
  @override
  String toString() => message;
}

/// Thin wrapper around the VYBE Cabs REST API.
/// Every call returns the "data" part of the reply or throws an [ApiException] with a message safe to show.
class Api {
  static String? token;
  static void Function()? onUnauthorized;
  static const Duration _timeout = Duration(seconds: 20);

  static Map<String, String> _headers({bool json = true}) => {
        'Accept': 'application/json',
        'X-Lang': I18n.lang.isEmpty ? 'en' : I18n.lang,
        if (json) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<dynamic> get(String path) => _send('GET', path);
  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send('POST', path, body);
  static Future<dynamic> put(String path, Map<String, dynamic> body) => _send('PUT', path, body);
  static Future<dynamic> delete(String path) => _send('DELETE', path);

  /// Sends one file (a document photo) with extra form fields.
  static Future<dynamic> upload(String path, Map<String, String> fields, String filePath) async {
    http.Response res;
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$apiBaseUrl/$path'));
      req.headers.addAll(_headers(json: false));
      req.fields.addAll(fields);
      req.files.add(await http.MultipartFile.fromPath('file', filePath));
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 90)));
    } on TimeoutException {
      throw ApiException('The upload is taking too long. Please try again on a better connection.', 0);
    } catch (_) {
      throw ApiException('No internet connection. Please check and try again.', 0);
    }
    return _decode(res);
  }

  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('$apiBaseUrl/$path');
    final payload = jsonEncode(body ?? <String, dynamic>{});
    http.Response res;
    try {
      if (method == 'GET') {
        res = await http.get(uri, headers: _headers()).timeout(_timeout);
      } else if (method == 'POST') {
        res = await http.post(uri, headers: _headers(), body: payload).timeout(_timeout);
      } else if (method == 'PUT') {
        res = await http.put(uri, headers: _headers(), body: payload).timeout(_timeout);
      } else {
        res = await http.delete(uri, headers: _headers()).timeout(_timeout);
      }
    } on TimeoutException {
      throw ApiException('The server is taking too long. Please try again.', 0);
    } catch (_) {
      throw ApiException('No internet connection. Please check and try again.', 0);
    }
    return _decode(res);
  }

  static dynamic _decode(http.Response res) {
    Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Unexpected reply from the server (${res.statusCode}).', res.statusCode);
    }
    if (json['ok'] == true) {
      return json['data'];
    }
    if (res.statusCode == 401 && token != null) {
      onUnauthorized?.call();
    }
    throw ApiException((json['error'] ?? 'Something went wrong.').toString(), res.statusCode);
  }
}
