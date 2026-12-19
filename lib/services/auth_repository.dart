import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/afdd_models.dart';

class AuthUser {
  final String id;
  final String? accessToken;
  final String? sessionCookie;
  final String displayName;
  final UserRole role;

  const AuthUser({
    required this.id,
    this.accessToken,
    this.sessionCookie,
    required this.displayName,
    required this.role,
  });
}

class LoginRequest {
  final String username;
  final String password;
  final UserRole role;

  const LoginRequest({
    required this.username,
    required this.password,
    required this.role,
  });
}

abstract interface class AuthRepository {
  Future<AuthUser> signIn(LoginRequest request);
}

class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

class SmartGridAuthRepository implements AuthRepository {
  const SmartGridAuthRepository({this.client});

  final http.Client? client;
  static const baseUrl = String.fromEnvironment('SMARTGRID_BASE_URL',
      defaultValue: 'https://smartgrid.ifc.com.vn:6336');

  @override
  Future<AuthUser> signIn(LoginRequest request) async {
    final connection = client ?? http.Client();
    try {
      final response = await connection
          .post(
            Uri.parse(baseUrl).resolve('/api/login'),
            headers: {'Content-Type': 'application/json'},
            body: utf8.encode(jsonEncode({
              'username': request.username,
              'password': request.password,
            })),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 400 || response.statusCode == 401) {
        throw const AuthException('Tài khoản hoặc mật khẩu không đúng.');
      }
      if (response.statusCode != 200) {
        throw const AuthException(
            'SmartGrid không thể đăng nhập lúc này. Vui lòng thử lại sau.');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      String? token;
      String? cookie;
      Object? profile;
      if (data case [{'ok': true, 'mataikhoan': final accountId}, ...]) {
        cookie = RegExp(r'(?:^|,\s*)(sid=[^;,\s]+)')
            .firstMatch(response.headers['set-cookie'] ?? '')
            ?.group(1);
        // Browsers manage HttpOnly cookies and hide Set-Cookie from Dart.
        final me = await connection.get(
          Uri.parse(baseUrl).resolve('/api/me'),
          headers: {if (cookie != null) 'Cookie': cookie},
        ).timeout(const Duration(seconds: 15));
        if (me.statusCode != 200) {
          throw const AuthException(
              'Không thể xác nhận phiên đăng nhập SmartGrid.');
        }
        profile = jsonDecode(utf8.decode(me.bodyBytes));
        if (profile is! Map ||
            profile['user'] is! Map ||
            profile['user']['mataikhoan'].toString() != accountId.toString()) {
          throw const FormatException();
        }
      } else if (data case {'accessToken': String jwt}
          when jwt.trim().isNotEmpty) {
        token = jwt;
        profile = data;
      }
      if (profile case {'user': Map<String, dynamic> user}) {
        final id = user['mataikhoan'];
        final name = user['tennguoidung'] ?? user['ten'];
        if ((id is int || id is String && id.trim().isNotEmpty) &&
            user['result'] == null) {
          return AuthUser(
              id: id.toString(),
              accessToken: token,
              sessionCookie: cookie,
              displayName: name is String && name.trim().isNotEmpty
                  ? name
                  : request.username,
              role: request.role);
        }
      }
      throw const FormatException();
    } on FormatException {
      throw const AuthException('Dữ liệu đăng nhập từ SmartGrid không hợp lệ.');
    } on TimeoutException {
      throw const AuthException(
          'SmartGrid phản hồi quá lâu. Vui lòng thử lại.');
    } on http.ClientException {
      throw const AuthException('Không thể kết nối đến SmartGrid.');
    } finally {
      if (client == null) connection.close();
    }
  }
}
