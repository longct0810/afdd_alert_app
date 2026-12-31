import 'dart:async';

import 'package:afdd_alert_app/main.dart';
import 'package:afdd_alert_app/notifications/notification_settings_screen.dart';
import 'package:afdd_alert_app/notifications/push_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePushGateway implements PushGateway {
  @override
  bool supported = true;
  bool savedEnabled = false,
      active = false,
      deny = false,
      tokenFailure = false,
      revokeFailure = false;
  int initCalls = 0, tokenCalls = 0, permissionPrompts = 0, revokeCalls = 0;
  final tokens = StreamController<String>.broadcast(sync: true);
  final messages = StreamController<PushNotice>.broadcast(sync: true);
  final taps = StreamController<PushNotice>.broadcast(sync: true);
  final shown = <PushNotice>[];
  PushNotice? coldStart;
  @override
  Stream<String> get tokenChanges => tokens.stream;
  @override
  Stream<PushNotice> get foreground => messages.stream;
  @override
  Stream<PushNotice> get opened => taps.stream;
  @override
  Future<void> initialize() async {
    initCalls++;
  }

  @override
  Future<bool> readEnabled() async => savedEnabled;
  @override
  Future<void> saveEnabled(bool enabled) async {
    savedEnabled = enabled;
  }

  @override
  Future<PushPermission> permission({bool request = false}) async {
    if (request) permissionPrompts++;
    return deny ? PushPermission.denied : PushPermission.authorized;
  }

  @override
  Future<String?> token() async {
    tokenCalls++;
    if (tokenFailure) throw Exception('offline');
    return 'test-device-token';
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    active = enabled;
  }

  @override
  Future<void> revoke() async {
    revokeCalls++;
    if (revokeFailure) throw Exception('offline');
  }

  @override
  Future<void> show(PushNotice notice) async {
    shown.add(notice);
  }

  @override
  Future<PushNotice?> initialNotice() async => coldStart;
  Future<void> close() async {
    await tokens.close();
    await messages.close();
    await taps.close();
  }
}

const notice = PushNotice(
  id: 'message-1',
  title: 'Thông báo thử',
  body: 'Nội dung từ Firebase',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  test(
    'initialization does not request permission or obtain a token before opt-in',
    () async {
      final gateway = FakePushGateway();
      final c = PushController(gateway);
      await c.initialize();
      expect(c.initialized, isTrue);
      expect(c.enabled, isFalse);
      expect(gateway.permissionPrompts, 0);
      expect(gateway.tokenCalls, 0);
      gateway.messages.add(notice);
      await Future<void>.delayed(Duration.zero);
      expect(gateway.shown, isEmpty);
      c.dispose();
      await gateway.close();
    },
  );
  test(
    'enable requests permission, gets token, handles rotation and avoids duplicate foreground displays',
    () async {
      final gateway = FakePushGateway();
      final c = PushController(gateway);
      await c.enable();
      expect(c.canReceive, isTrue);
      expect(c.token, 'test-device-token');
      expect(gateway.permissionPrompts, 1);
      gateway.tokens.add('rotated-token');
      expect(c.token, 'rotated-token');
      gateway.messages.add(notice);
      gateway.messages.add(notice);
      await Future<void>.delayed(Duration.zero);
      expect(gateway.shown.length, 1);
      // Displaying a foreground notification must not consume the later tap.
      gateway.taps.add(notice);
      expect(c.takeNotice()?.id, notice.id);
      gateway.taps.add(notice);
      expect(c.takeNotice(), isNull);
      c.dispose();
      await gateway.close();
    },
  );
  test(
    'permission denial never registers a token or shows foreground notifications',
    () async {
      final gateway = FakePushGateway()..deny = true;
      final c = PushController(gateway);
      await c.enable();
      expect(c.permission, PushPermission.denied);
      expect(c.token, isNull);
      expect(gateway.tokenCalls, 0);
      expect(gateway.active, isFalse);
      gateway.messages.add(notice);
      await Future<void>.delayed(Duration.zero);
      expect(gateway.shown, isEmpty);
      c.dispose();
      await gateway.close();
    },
  );
  test(
    'failed token lookup can recover without duplicate initialization',
    () async {
      final gateway = FakePushGateway()
        ..savedEnabled = true
        ..tokenFailure = true;
      final c = PushController(gateway);
      await c.initialize();
      expect(c.error, isNotNull);
      expect(c.initialized, isTrue);
      gateway.tokenFailure = false;
      await c.refresh();
      expect(c.token, 'test-device-token');
      expect(c.error, isNull);
      expect(gateway.initCalls, 1);
      c.dispose();
      await gateway.close();
    },
  );
  test(
    'disable revokes a token before claiming success and ignores later rotation',
    () async {
      final gateway = FakePushGateway();
      final c = PushController(gateway);
      await c.enable();
      gateway.revokeFailure = true;
      await c.disable();
      expect(c.enabled, isTrue);
      expect(c.error, isNotNull);
      gateway.revokeFailure = false;
      await c.disable();
      expect(c.enabled, isFalse);
      expect(c.token, isNull);
      gateway.tokens.add('late-token');
      expect(c.token, isNull);
      expect(gateway.savedEnabled, isFalse);
      c.dispose();
      await gateway.close();
    },
  );
  test('cold-start tap survives a failed token lookup', () async {
    final gateway = FakePushGateway()
      ..savedEnabled = true
      ..tokenFailure = true
      ..coldStart = notice;
    final c = PushController(gateway);
    await c.initialize();
    expect(c.error, isNotNull);
    expect(c.takeNotice()?.id, notice.id);
    c.dispose();
    await gateway.close();
  });
  testWidgets('resuming the app refreshes permission outside settings', (
    tester,
  ) async {
    final gateway = FakePushGateway();
    final c = PushController(gateway);
    await c.enable();
    await tester.pumpWidget(AfddAlertApp(notifications: c));
    await tester.pumpAndSettle();
    gateway.deny = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(c.permission, PushPermission.denied);
    expect(c.canReceive, isFalse);
    expect(c.token, isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await gateway.close();
  });
  test('unsupported platforms do not initialize native Firebase', () async {
    final gateway = FakePushGateway()..supported = false;
    final c = PushController(gateway);
    await c.enable();
    expect(gateway.initCalls, 0);
    expect(c.token, isNull);
    c.dispose();
    await gateway.close();
  });
  test(
    'cold-start notification is preserved and payload fields are bounded',
    () async {
      final gateway = FakePushGateway()..coldStart = notice;
      final c = PushController(gateway);
      await c.initialize();
      expect(c.takeNotice()?.title, notice.title);
      final bounded = PushNotice.fromJson({
        'id': 'x',
        'title': 'A' * 300,
        'body': 'B' * 5000,
        'url': 'https://untrusted.invalid',
      });
      expect(bounded.title.length, 256);
      expect(bounded.body.length, 4000);
      expect(bounded.toJson().containsKey('url'), isFalse);
      c.dispose();
      await gateway.close();
    },
  );
  testWidgets(
    'settings enable notifications and copy the current token only on request',
    (tester) async {
      final gateway = FakePushGateway();
      final c = PushController(gateway);
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await tester.pumpWidget(
        MaterialApp(home: NotificationSettingsScreen(controller: c)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('push-copy-token')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('push-enable')));
      await tester.pumpAndSettle();
      expect(find.text('Đã bật nhận thông báo'), findsOneWidget);
      expect(clipboard, isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('push-copy-token')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('push-copy-token')));
      await tester.pumpAndSettle();
      expect(clipboard, 'test-device-token');
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await gateway.close();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    },
  );
  testWidgets(
    'tapping a message shows its content without arbitrary link navigation',
    (tester) async {
      final gateway = FakePushGateway();
      final c = PushController(gateway);
      await c.enable();
      await tester.pumpWidget(AfddAlertApp(notifications: c));
      await tester.pumpAndSettle();
      gateway.taps.add(notice);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(notice.body), findsOneWidget);
      gateway.tokens.add('rotated-token');
      await tester.pumpAndSettle();
      expect(find.text(notice.body), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Đóng'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await gateway.close();
    },
  );
}
