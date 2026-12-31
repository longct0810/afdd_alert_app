import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_repository.dart';

abstract interface class AuthSessionStore {
  Future<AuthUser?> readSession();
  Future<void> saveSession(AuthUser user);
  Future<void> clearSession();
  Future<String?> readAccount();
  Future<void> saveAccount(String? account);
}

class DeviceAuthSessionStore implements AuthSessionStore {
  static const _sessionKey = 'smartgrid.auth.session.v1';
  static const _accountKey = 'smartgrid.saved_account';

  final FlutterSecureStorage secureStorage;
  const DeviceAuthSessionStore(
      {this.secureStorage = const FlutterSecureStorage()});

  @override
  Future<AuthUser?> readSession() async {
    final stored = await secureStorage.read(key: _sessionKey);
    if (stored == null || stored.isEmpty) return null;

    Object? decoded;
    try {
      decoded = jsonDecode(stored);
    } on FormatException {
      await clearSession();
      return null;
    }
    if (decoded is! Map<String, dynamic>) {
      await clearSession();
      return null;
    }

    final id = decoded['id'];
    final categoryId = decoded['categoryId'];
    final name = decoded['displayName'];
    final accountType = MobileAccountType.parse(decoded['accountType']);
    final token = decoded['accessToken'];
    final cookie = decoded['sessionCookie'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        accountType == null ||
        accountType == MobileAccountType.ami &&
            (categoryId is! String || categoryId.trim().isEmpty) ||
        (token is! String || token.isEmpty) &&
            (cookie is! String || cookie.isEmpty)) {
      await clearSession();
      return null;
    }

    return AuthUser(
      id: id,
      categoryId: categoryId is String ? categoryId : null,
      displayName: name,
      accountType: accountType,
      accessToken: token is String ? token : null,
      sessionCookie: cookie is String ? cookie : null,
    );
  }

  @override
  Future<void> saveSession(AuthUser user) async {
    if (user.accessToken?.isNotEmpty != true &&
        user.sessionCookie?.isNotEmpty != true) {
      throw StateError('Không có thông tin phiên để lưu an toàn.');
    }
    await secureStorage.write(
        key: _sessionKey,
        value: jsonEncode({
          'id': user.id,
          'categoryId': user.categoryId,
          'displayName': user.displayName,
          'accountType': user.accountType.code,
          'accessToken': user.accessToken,
          'sessionCookie': user.sessionCookie,
        }));
  }

  @override
  Future<void> clearSession() async {
    await secureStorage.delete(key: _sessionKey);
  }

  @override
  Future<String?> readAccount() async =>
      (await SharedPreferences.getInstance()).getString(_accountKey);

  @override
  Future<void> saveAccount(String? account) async {
    final preferences = await SharedPreferences.getInstance();
    if (account == null || account.trim().isEmpty) {
      await preferences.remove(_accountKey);
      return;
    }
    final saved = await preferences.setString(_accountKey, account.trim());
    if (!saved) throw StateError('Không thể lưu tài khoản trên thiết bị.');
  }
}
