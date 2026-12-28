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
  );

  test('SmartGrid login sends only credentials and reads the session',
      () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(
          request.url.toString(), 'https://dev1app.ifc.com.vn:6573/api/login');
      expect(request.headers['content-type'], 'application/json');
      expect(jsonDecode(utf8.decode(request.bodyBytes)), {
        'username': login.username,
        'password': login.password,
      });
      return http.Response.bytes(
          utf8.encode(
            '{"user":{"mataikhoan":7,"loaitaikhoan_mb":0,"tennguoidung":"Hà","danhmucid":"001"},"accessToken":"jwt"}',
          ),
          200);
    });
    final user = await SmartGridAuthRepository(client: client).signIn(login);
    expect(user.id, '7');
    expect(user.displayName, 'Hà');
    expect(user.categoryId, '001');
    expect(user.accessToken, 'jwt');
    expect(user.accountType, MobileAccountType.stationTechnician);
    expect(user.role, UserRole.manager);
  });

  test('login parses each supported account type from the API', () async {
    for (final (category, expectedType) in [
      (-1, MobileAccountType.allBranches),
      ('0', MobileAccountType.stationTechnician),
      (1, MobileAccountType.ami),
      ('2', MobileAccountType.dreamHome),
    ]) {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/login');
        return http.Response(
            jsonEncode([
              {
                'ok': true,
                'mataikhoan': 7,
                'ten': 'Operator',
                'danhmucid': '001001002001',
                'loaitaikhoan_mb': category,
              }
            ]),
            200,
            headers: {'set-cookie': 'sid=test; Secure; HttpOnly'});
      });
      final user = await SmartGridAuthRepository(client: client).signIn(login);
      expect(user.sessionCookie, 'sid=test');
      expect(user.accountType, expectedType);
      expect(user.categoryId, '001001002001');
      expect(
        user.role,
        expectedType == MobileAccountType.dreamHome
            ? UserRole.customer
            : UserRole.manager,
      );
    }
  });

  test('rejects failed sessions and missing or unsupported account types',
      () async {
    for (final response in [
      http.Response('{}', 401),
      http.Response('[{"ok":false,"mataikhoan":7,"loaitaikhoan_mb":0}]', 200),
      http.Response('invalid', 200),
      http.Response('{"user":{"mataikhoan":7}}', 200),
      http.Response('{"accessToken":"jwt"}', 200),
      http.Response(
          '{"user":{"mataikhoan":7,"loaitaikhoan_mb":99},"accessToken":"jwt"}',
          200),
      http.Response(
          '{"user":{"mataikhoan":7,"loaitaikhoan_mb":1},"accessToken":"jwt"}',
          200),
    ]) {
      final repository = SmartGridAuthRepository(
        client: MockClient((_) async => response),
      );
      await expectLater(
          repository.signIn(login), throwsA(isA<AuthException>()));
    }
  });
}
