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
            '{"user":{"mataikhoan":7,"danhmucid":-1,"tennguoidung":"Hà"},"accessToken":"jwt"}',
          ),
          200);
    });
    final user = await SmartGridAuthRepository(client: client).signIn(login);
    expect(user.id, '7');
    expect(user.displayName, 'Hà');
    expect(user.accessToken, 'jwt');
    expect(user.role, UserRole.customer);
  });

  test('login alone determines the dashboard regardless of role selection',
      () async {
    for (final category in [0, '23', -1, '-1', null, 'invalid']) {
      final manager = category == 0 || category == '23';
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/login');
        return http.Response(
            jsonEncode([
              {
                'ok': true,
                'mataikhoan': 7,
                'ten': 'Operator',
                if (category != null) 'danhmucid': category,
              }
            ]),
            200,
            headers: {'set-cookie': 'sid=test; Secure; HttpOnly'});
      });
      final user =
          await SmartGridAuthRepository(client: client).signIn(LoginRequest(
        username: login.username,
        password: login.password,
        role: manager ? UserRole.customer : UserRole.manager,
      ));
      expect(user.sessionCookie, 'sid=test');
      expect(user.role, manager ? UserRole.manager : UserRole.customer);
    }
  });

  test('rejects failed or incomplete sessions', () async {
    for (final response in [
      http.Response('{}', 401),
      http.Response('[{"ok":false,"mataikhoan":7,"danhmucid":0}]', 200),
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
