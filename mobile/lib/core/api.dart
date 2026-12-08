import '../core/i18n.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class ApiError implements Exception {
  final int status;
  final String message;
  ApiError(this.status, this.message);
  @override
  String toString() => message;
}

/// Goi REST API cua backend. Dia chi may chu luu trong may (doi o man Dang nhap / Tai khoan).
class Api {
  Api._();
  static final Api I = Api._();

  static const _kBase = 'api_base';
  static const _kToken = 'api_token';

  String baseUrl = const String.fromEnvironment('API_BASE', defaultValue: 'http://localhost:8080');
  String? token;
  void Function()? onUnauthorized;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    baseUrl = p.getString(_kBase) ?? baseUrl;
    token = p.getString(_kToken);
  }

  Future<void> setBase(String url) async {
    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final p = await SharedPreferences.getInstance();
    await p.setString(_kBase, baseUrl);
  }

  Future<void> setToken(String? t) async {
    token = t;
    final p = await SharedPreferences.getInstance();
    if (t == null) {
      await p.remove(_kToken);
    } else {
      await p.setString(_kToken, t);
    }
  }

  Uri uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return Uri.parse('$baseUrl/api$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) =>
      _send(() => http.get(uri(path, query), headers: _headers));

  Future<dynamic> post(String path, [Object? body]) =>
      _send(() => http.post(uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> put(String path, [Object? body]) =>
      _send(() => http.put(uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> patch(String path, [Object? body]) =>
      _send(() => http.patch(uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> delete(String path) => _send(() => http.delete(uri(path), headers: _headers));

  Future<dynamic> _send(Future<http.Response> Function() f) async {
    http.Response r;
    try {
      r = await f().timeout(const Duration(seconds: 30));
    } catch (e) {
      throw ApiError(0, trf('Không kết nối được máy chủ ({0}). Kiểm tra mạng hoặc địa chỉ máy chủ.', [baseUrl]));
    }
    final text = utf8.decode(r.bodyBytes);
    dynamic data;
    if (text.isNotEmpty) {
      try {
        data = jsonDecode(text);
      } catch (_) {
        data = text;
      }
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return data;
    if (r.statusCode == 401 && token != null) onUnauthorized?.call();
    final msg = data is Map && data['message'] != null ? '${data['message']}' : trf('Lỗi {0}', [r.statusCode]);
    throw ApiError(r.statusCode, msg);
  }

  /// Tai tep (bao cao, tep dinh kem, tep PR): mo bang trinh duyet / ung dung cua may
  Future<void> openDownload(String path, [Map<String, dynamic>? query]) async {
    final q = <String, dynamic>{...?query, 'access_token': token};
    final u = uri(path, q);
    if (!await launchUrl(u, mode: LaunchMode.externalApplication)) {
      throw ApiError(0, 'Không mở được liên kết tải về'.tr);
    }
  }
}
