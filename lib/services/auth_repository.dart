import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/afdd_models.dart';

class AuthUser {
  final String id;
  final String? categoryId;
  final String? accessToken;
  final String? sessionCookie;
  final String displayName;
  final MobileAccountType accountType;

  const AuthUser({
    required this.id,
    this.categoryId,
    this.accessToken,
    this.sessionCookie,
    required this.displayName,
    required this.accountType,
  });

  UserRole get role => accountType == MobileAccountType.dreamHome
      ? UserRole.customer
      : UserRole.manager;
}

enum MobileAccountType {
  allBranches(-1, 'Quản lý toàn bộ 6 nhánh'),
  stationTechnician(0, 'Kỹ thuật trạm'),
  ami(1, 'AMI'),
  dreamHome(2, 'Dreamhome');

  final int code;
  final String label;

  const MobileAccountType(this.code, this.label);

  static MobileAccountType? parse(Object? value) {
    final code = switch (value) {
      int code => code,
      String value => int.tryParse(value.trim()),
      _ => null,
    };
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class LoginRequest {
  final String username;
  final String password;

  const LoginRequest({
    required this.username,
    required this.password,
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
      defaultValue: 'https://dev1app.ifc.com.vn:6573');
  static const authBaseUrl =
      String.fromEnvironment('SMARTGRID_AUTH_BASE_URL', defaultValue: baseUrl);

  @override
  Future<AuthUser> signIn(LoginRequest request) async {
    final connection = client ?? http.Client();
    try {
      final response = await connection
          .post(
            Uri.parse(authBaseUrl).resolve('/api/login'),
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
      Object? profile;
      if (data is List &&
          data.isNotEmpty &&
          data.first is Map<String, dynamic> &&
          (data.first as Map<String, dynamic>)['ok'] == true) {
        profile = data.first;
      } else if (data is Map<String, dynamic>) {
        final jwt = data['accessToken'];
        if (jwt is String && jwt.trim().isNotEmpty) token = jwt;
        profile = data['user'] ?? data['data'] ?? data;
      }
      final cookie = RegExp(r'(?:^|,\s*)(sid=[^;,\s]+)')
          .firstMatch(response.headers['set-cookie'] ?? '')
          ?.group(1);
      if (profile case Map<String, dynamic> user) {
        final accountType = MobileAccountType.parse(user['loaitaikhoan_mb']);
        final id = user['mataikhoan'];
        final name = user['tennguoidung'] ?? user['ten'];
        if (id is! int && (id is! String || id.trim().isEmpty) ||
            user['result'] != null) {
          throw const FormatException();
        }
        if (accountType == null) {
          throw const AuthException(
              'Tài khoản chưa có loại tài khoản được hỗ trợ.');
        }
        final categoryId = user['danhmucid'] is String
            ? (user['danhmucid'] as String).trim()
            : null;
        if (accountType == MobileAccountType.ami &&
            (categoryId == null || categoryId.isEmpty)) {
          throw const AuthException('Tài khoản AMI chưa được cấp mã danh mục.');
        }
        return AuthUser(
          id: id.toString(),
          categoryId: categoryId,
          accessToken: token,
          sessionCookie: cookie,
          displayName: name is String && name.trim().isNotEmpty
              ? name
              : request.username,
          accountType: accountType,
        );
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
