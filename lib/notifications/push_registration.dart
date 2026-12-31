import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_repository.dart';

class PushRegistrationException implements Exception {
  final String message;
  const PushRegistrationException(this.message);

  @override
  String toString() => message;
}

abstract interface class PushRegistration {
  Future<void> setAccount(AuthUser? user);
  Future<void> sync(String? token);
}

class SmartGridPushRegistration implements PushRegistration {
  final http.Client? client;
  final String baseUrl;
  AuthUser? _user;
  Future<void> _queue = Future.value();
  SmartGridPushRegistration({
    this.client,
    this.baseUrl = SmartGridAuthRepository.baseUrl,
  });

  String get _platform => kIsWeb
      ? 'web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'android',
          TargetPlatform.iOS => 'ios',
          _ => throw UnsupportedError(
            'Push registration is not configured for this platform.',
          ),
        };

  Future<void> _serial(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.catchError((Object _) {});
    return result;
  }

  Future<String> _installationId() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'amiss.push.installation_id';
    final existing = prefs.getString(key);
    if (existing != null) return existing;
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final id =
        '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
    if (!await prefs.setString(key, id)) {
      throw const PushRegistrationException('Không lưu được mã thiết bị.');
    }
    return id;
  }

  Future<void> _call(AuthUser user, String? token) async {
    if (user.accessToken?.isNotEmpty != true) {
      throw const PushRegistrationException(
        'Vui lòng đăng nhập lại để đồng bộ thông báo.',
      );
    }
    final id = await _installationId();
    final uri = Uri.parse(
      baseUrl,
    ).resolve('/api/mobile/v1/push/devices${token == null ? '/$id' : ''}');
    if (uri.scheme != 'https') {
      throw const PushRegistrationException('API thông báo cần kết nối HTTPS.');
    }
    final request = http.Request(token == null ? 'DELETE' : 'PUT', uri)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer ${user.accessToken}',
        'Accept': 'application/json',
      });
    if (token != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode({
        'installationId': id,
        'token': token,
        'platform': _platform,
      });
    }
    final connection = client ?? http.Client();
    try {
      final response = await connection
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != (token == null ? 204 : 200)) {
        throw PushRegistrationException(
          'Chưa đồng bộ được thông báo với SmartGrid (HTTP ${response.statusCode}).',
        );
      }
      if (token != null && !_isRegistered(response.body)) {
        throw const PushRegistrationException(
          'SmartGrid chưa xác nhận đăng ký thiết bị.',
        );
      }
    } finally {
      if (client == null) connection.close();
    }
  }

  bool _isRegistered(String body) {
    try {
      final value = jsonDecode(body);
      return value is Map && value['registered'] == true;
    } on FormatException {
      return false;
    }
  }

  @override
  Future<void> setAccount(AuthUser? user) => _serial(() async {
    if (_user != null && _user!.id != user?.id) await _call(_user!, null);
    _user = user;
  });

  @override
  Future<void> sync(String? token) => _serial(() async {
    final user = _user;
    if (user == null) return;
    // DELETE is idempotent and also removes registrations from a previous run.
    await _call(user, token);
  });
}
