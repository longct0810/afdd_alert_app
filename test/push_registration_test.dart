import 'push_notifications_test.dart' as fakes;
import 'package:afdd_alert_app/notifications/push_controller.dart';
import 'dart:convert';
import 'package:afdd_alert_app/notifications/push_registration.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const user = AuthUser(
  id: '18',
  displayName: 'Test',
  accountType: MobileAccountType.ami,
  accessToken: 'session-jwt',
);

class FakeRegistration implements PushRegistration {
  final tokens = <String?>[];
  bool fail = false;
  @override
  Future<void> setAccount(AuthUser? user) async {}
  @override
  Future<void> sync(String? token) async {
    if (fail) throw StateError('offline');
    tokens.add(token);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'controller registers after opt-in, rotates, retries and removes on disable',
    () async {
      final gateway = fakes.FakePushGateway();
      final registration = FakeRegistration();
      final controller = PushController(gateway, registration: registration);
      await controller.setAccount(user);
      await controller.initialize();
      expect(registration.tokens.whereType<String>(), isEmpty);
      registration.fail = true;
      await controller.enable();
      expect(controller.registered, isFalse);
      expect(controller.error, contains('SmartGrid'));
      registration.fail = false;
      await controller.refresh();
      expect(controller.registered, isTrue);
      expect(registration.tokens.last, 'test-device-token');
      gateway.tokens.add('rotated-token');
      await Future<void>.delayed(Duration.zero);
      expect(registration.tokens.last, 'rotated-token');
      await controller.disable();
      expect(registration.tokens.last, isNull);
      expect(controller.registered, isFalse);
      controller.dispose();
      await gateway.close();
    },
  );
  test('permission denial never sends a token to backend', () async {
    final gateway = fakes.FakePushGateway()..deny = true;
    final registration = FakeRegistration();
    final controller = PushController(gateway, registration: registration);
    await controller.setAccount(user);
    await controller.enable();
    expect(registration.tokens.whereType<String>(), isEmpty);
    expect(controller.registered, isFalse);
    controller.dispose();
    await gateway.close();
  });
  test(
    'authenticated registration rotates token and unregisters installation on logout',
    () async {
      final requests = <http.Request>[];
      final registry = SmartGridPushRegistration(
        client: MockClient((request) async {
          requests.add(request);
          return request.method == 'DELETE'
              ? http.Response('', 204)
              : http.Response('{"registered":true}', 200);
        }),
      );
      await registry.sync('before-login');
      expect(requests, isEmpty);
      await registry.setAccount(user);
      await registry.sync('token-one');
      await registry.sync('token-two');
      await registry.setAccount(null);
      expect(requests.length, 3);
      final first = jsonDecode(requests.first.body) as Map;
      expect(first['platform'], 'android');
      expect(requests.first.headers['Authorization'], 'Bearer session-jwt');
      expect(
        jsonDecode(requests[1].body)['installationId'],
        first['installationId'],
      );
      expect(jsonDecode(requests[1].body)['token'], 'token-two');
      expect(jsonDecode(requests[1].body)['platform'], 'android');
      expect(requests.last.method, 'DELETE');
      expect(
        requests.last.url.path,
        '/api/mobile/v1/push/devices/${first['installationId']}',
      );
      await registry.sync('after-logout');
      expect(requests.length, 3);
    },
  );
  test('registration reports the active iOS platform to SmartGrid', () async {
    final requests = <http.Request>[];
    final registry = SmartGridPushRegistration(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{"registered":true}', 200);
      }),
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await registry.setAccount(user);
      await registry.sync('ios-registration-token-123456');
      expect(jsonDecode(requests.single.body)['platform'], 'ios');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
  test(
    'server errors are retryable and never accepted as successful registration',
    () async {
      var fail = true;
      final registry = SmartGridPushRegistration(
        client: MockClient(
          (_) async => fail
              ? http.Response('{}', 503)
              : http.Response('{"registered":true}', 200),
        ),
      );
      await registry.setAccount(user);
      await expectLater(
        registry.sync('token'),
        throwsA(isA<PushRegistrationException>()),
      );
      fail = false;
      await registry.sync('token');
    },
  );
  test('failed logout keeps account so unregister can be retried', () async {
    var failDelete = true;
    final requests = <http.Request>[];
    final registry = SmartGridPushRegistration(
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'DELETE') {
          return http.Response('', failDelete ? 503 : 204);
        }
        return http.Response('{"registered":true}', 200);
      }),
    );
    await registry.setAccount(user);
    await registry.sync('token-one');
    await expectLater(registry.setAccount(null), throwsA(isA<Exception>()));
    failDelete = false;
    await registry.setAccount(null);
    expect(requests.where((r) => r.method == 'DELETE').length, 2);
    expect(requests.last.headers['Authorization'], 'Bearer session-jwt');
    await registry.sync('after-logout');
    expect(requests.length, 3);
  });

  test(
    'malformed success responses are retryable registration failures',
    () async {
      for (final body in [
        '<html>proxy error</html>',
        '[]',
        'null',
        '{}',
        '{"registered":false}',
      ]) {
        final registry = SmartGridPushRegistration(
          client: MockClient((_) async => http.Response(body, 200)),
        );
        await registry.setAccount(user);
        await expectLater(
          registry.sync('token'),
          throwsA(isA<PushRegistrationException>()),
        );
      }
    },
  );

  test('failed unregister keeps notifications enabled for retry', () async {
    final gateway = fakes.FakePushGateway();
    final registration = FakeRegistration();
    final controller = PushController(gateway, registration: registration);
    await controller.setAccount(user);
    await controller.enable();
    registration.fail = true;
    await controller.disable();
    expect(controller.enabled, isTrue);
    expect(controller.token, isNotNull);
    expect(controller.error, isNotNull);
    registration.fail = false;
    await controller.disable();
    expect(controller.enabled, isFalse);
    expect(registration.tokens.last, isNull);
    controller.dispose();
    await gateway.close();
  });
}
