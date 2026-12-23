import 'dart:async';

import 'package:afdd_alert_app/afdd_mqtt/afdd_breaker_icon.dart';
import 'package:afdd_alert_app/afdd_mqtt/afdd_mqtt_repository.dart';
import 'package:afdd_alert_app/afdd_mqtt/afdd_mqtt_screen.dart';
import 'package:afdd_alert_app/brand.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/widgets/personal_account_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('breaker icon exposes connectivity and alarm state',
      (tester) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const MaterialApp(
      home: Wrap(
        children: [
          AfddBreakerIcon(online: true, status: AfddArcStatus.normal),
          AfddBreakerIcon(online: false, status: AfddArcStatus.normal),
          AfddBreakerIcon(online: true, status: AfddArcStatus.arcing),
          AfddBreakerIcon(online: false, status: AfddArcStatus.arcing),
        ],
      ),
    ));

    expect(find.byType(AfddBreakerIcon), findsNWidgets(4));
    expect(find.bySemanticsLabel('AFDD đang kết nối, bình thường'),
        findsOneWidget);
    expect(
        find.bySemanticsLabel('AFDD mất kết nối, bình thường'), findsOneWidget);
    expect(find.bySemanticsLabel('AFDD đang kết nối, cảnh báo hồ quang'),
        findsOneWidget);
    expect(find.bySemanticsLabel('AFDD mất kết nối, cảnh báo hồ quang'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('device registration saves selected installation location',
      (tester) async {
    final connection = _FakeConnection();
    final store = _MemoryStore();
    final repository = AfddMqttRepository(connection: connection, store: store);

    await tester.pumpWidget(MaterialApp(
      home: AfddMqttScreen(
        user: const AuthUser(
          id: '7',
          displayName: 'Test',
          accountType: MobileAccountType.dreamHome,
        ),
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Khai báo thiết bị'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'IMEI'), '8605210573045640');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'ID thiết bị / số công tơ'),
        '2553000025');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phòng bếp').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pumpAndSettle();

    expect(store.devices.single.location, 'Phòng bếp');
    expect(find.textContaining(AfddMqttConfig.host), findsNothing);
    Future<void> send(String value) async {
      connection._messages.add(AfddMqttPacket(store.devices.single.topic,
          '{"imei":"8605210573045640","socongto":"2553000025","sukien":"C_53_99","value":"$value"}'));
      await tester.pumpAndSettle();
    }

    await send('START');
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Đã xem'));
    await tester.pumpAndSettle();
    await send('START');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Cảnh báo hồ quang ·'), findsOneWidget);
    await send('STOP');
    expect(find.textContaining('Cảnh báo hồ quang ·'), findsNothing);
    await send('START');
    expect(find.byType(AlertDialog), findsOneWidget);
    await send('STOP');
    expect(find.text('Cảnh báo đã kết thúc'), findsOneWidget);
    await tester.tap(find.text('Đã xem'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phòng bếp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dreamhome tabs allow filtering and updating AFDD locations',
      (tester) async {
    final connection = _FakeConnection();
    final store = _MemoryStore()
      ..devices.add(const AfddDevice(
        imei: '8605210573045640',
        deviceId: '2553000025',
        location: 'Phòng bếp',
      ));
    final repository = AfddMqttRepository(connection: connection, store: store);

    await tester.pumpWidget(MaterialApp(
      home: AfddMqttScreen(
        user: const AuthUser(
          id: '7',
          displayName: 'Test',
          accountType: MobileAccountType.dreamHome,
        ),
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('An toàn điện trong nhà'), findsOneWidget);
    expect(find.text('Nhà'), findsOneWidget);
    await tester.tap(find.text('Thiết bị'));
    await tester.pumpAndSettle();
    expect(find.text('Thiết bị trong nhà'), findsOneWidget);
    expect(find.text('Phòng bếp'), findsOneWidget);

    await tester.tap(find.text('AFDD 2553000025'));
    await tester.pumpAndSettle();
    expect(find.text('IMEI: 8605210573045640'), findsOneWidget);
    await tester.tap(find.text('Đổi vị trí'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phòng khách').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
    await tester.pumpAndSettle();

    expect(store.devices.single.location, 'Phòng khách');
    expect(find.text('Phòng khách'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dreamhome personal tab uses the shared account layout',
      (tester) async {
    final repository = AfddMqttRepository(
      connection: _FakeConnection(),
      store: _MemoryStore(),
    );
    await tester.pumpWidget(MaterialApp(
      home: AfddMqttScreen(
        user: const AuthUser(
          id: '7',
          displayName: 'Test',
          accountType: MobileAccountType.dreamHome,
        ),
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();

    expect(find.byType(PersonalAccountView), findsOneWidget);
    expect(find.text('$appName • $appVersion'), findsOneWidget);
    expect(find.text('Quản lý thiết bị và vị trí'), findsOneWidget);
    expect(find.text('Đăng xuất'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dreamhome header does not show a back button when pushed',
      (tester) async {
    final repository = AfddMqttRepository(
      connection: _FakeConnection(),
      store: _MemoryStore(),
    );
    final user = const AuthUser(
      id: '7',
      displayName: 'Test',
      accountType: MobileAccountType.dreamHome,
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AfddMqttScreen(user: user, repository: repository),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FakeConnection implements AfddMqttConnection {
  final _messages = StreamController<AfddMqttPacket>.broadcast();
  final _states = StreamController<AfddMqttConnectionState>.broadcast();

  @override
  Stream<AfddMqttPacket> get messages => _messages.stream;

  @override
  Stream<AfddMqttConnectionState> get connectionStates => _states.stream;

  @override
  Future<void> connect() async {
    _states.add(AfddMqttConnectionState.connected);
  }

  @override
  Future<void> subscribe(String topic) async {}

  @override
  void close() {
    _messages.close();
    _states.close();
  }
}

class _MemoryStore implements AfddDeviceStore {
  final List<AfddDevice> devices = [];

  @override
  Future<List<AfddDevice>> load() async => [...devices];

  @override
  Future<void> save(List<AfddDevice> next) async {
    devices
      ..clear()
      ..addAll(next);
  }
}
