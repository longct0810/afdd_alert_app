import 'dart:convert';

import 'package:afdd_alert_app/models/afdd_models.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const login = LoginRequest(
    username: 'operator',
    password: ' mẫu@ ',
    role: UserRole.manager,
  );

  test('SmartGrid login sends only credentials and reads the session',
      () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/login');
      expect(request.headers['content-type'], 'application/json');
      expect(jsonDecode(utf8.decode(request.bodyBytes)), {
        'username': login.username,
        'password': login.password,
      });
      return http.Response.bytes(
          utf8.encode(
            '{"user":{"mataikhoan":7,"tennguoidung":"Hà"},"accessToken":"jwt"}',
          ),
          200);
    });
    final user = await SmartGridAuthRepository(client: client).signIn(login);
    expect(user.id, '7');
    expect(user.displayName, 'Hà');
    expect(user.accessToken, 'jwt');
    expect(user.role, login.role);
  });

  test('confirms the session cookie against the same account', () async {
    var id = 7;
    final client = MockClient((request) async {
      if (request.url.path == '/api/login') {
        return http.Response('[{"ok":true,"mataikhoan":7}]', 200,
            headers: {'set-cookie': 'sid=test; Secure; HttpOnly'});
      }
      expect(request.method, 'GET');
      expect(request.url.path, '/api/me');
      expect(request.headers['cookie'], 'sid=test');
      return http.Response('{"user":{"mataikhoan":$id}}', 200);
    });
    final repository = SmartGridAuthRepository(client: client);
    expect((await repository.signIn(login)).sessionCookie, 'sid=test');
    id = 8;
    await expectLater(repository.signIn(login), throwsA(isA<AuthException>()));
  });

  test('rejects failed or incomplete sessions', () async {
    for (final response in [
      http.Response('{}', 401),
      http.Response('invalid', 200),
      http.Response('{"user":{"mataikhoan":7}}', 200),
      http.Response('{"accessToken":"jwt"}', 200),
    ]) {
      final repository = SmartGridAuthRepository(
        client: MockClient((_) async => response),
      );
      await expectLater(
          repository.signIn(login), throwsA(isA<AuthException>()));
    }
  });
}
