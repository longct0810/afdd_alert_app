import 'dart:async';

import 'package:afdd_alert_app/afdd_mqtt/afdd_mqtt_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sample =
      '{"imei":"8605210573045640","socongto":"2553000025","sukien":"C_53_99","time":"2026-12-21 2:52:41","value":"START"}';

  test('builds the topic from numeric IMEI and device ID', () {
    final device = AfddDevice.fromInput(
      ' 8605210573045640 ',
      '2553000025',
      location: 'Phòng bếp',
    );

    expect(device.topic, 'HES/AMI/8605210573045640/2553000025');
    expect(device.location, 'Phòng bếp');
    expect(
      AfddDevice.fromJson(device.toJson()).location,
      'Phòng bếp',
    );
    expect(
      AfddDevice.fromJson({'imei': device.imei, 'deviceId': device.deviceId})
          .location,
      AfddDevice.unselectedLocation,
    );
    expect(
      () => AfddDevice.fromInput('imei', '2553000025'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AfddDevice.fromInput('8605210573045640', 'device-1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('uses a compact MQTT client identifier for legacy brokers', () {
    final identifier = MqttTcpAfddConnection.clientIdentifier(
      DateTime.utc(2026, 12, 22, 4, 52, 23),
    );

    expect(identifier, startsWith('afdd-'));
    expect(identifier.length, lessThanOrEqualTo(23));
    expect(identifier, matches(RegExp(r'^[A-Za-z0-9-]+$')));
  });

  test('maps AFDD start and stop events while preserving unknown events', () {
    final start = AfddTelemetry.parse(sample);
    final stop = AfddTelemetry.parse(sample.replaceAll('"START"', '"STOP"'));
    final otherEvent =
        AfddTelemetry.parse(sample.replaceAll('"C_53_99"', '"C_10_01"'));

    expect(start.arcStatus, AfddArcStatus.arcing);
    expect(stop.arcStatus, AfddArcStatus.normal);
    expect(otherEvent.arcStatus, isNull);
    expect(start.time, '2026-12-21 2:52:41');
  });

  test('registers a device only after the broker acknowledges subscription',
      () async {
    final connection = _FakeConnection();
    final store = _MemoryStore();
    final repository = AfddMqttRepository(connection: connection, store: store);

    final registration =
        repository.registerDevice('8605210573045640', '2553000025');
    expect(store.devices, isEmpty);
    await connection.subscriptionRequested.future;
    connection.acknowledgeSubscription();
    final device = await registration;

    expect(device.topic, 'HES/AMI/8605210573045640/2553000025');
    expect(store.devices, [device]);
  });

  test('does not save a rejected subscription', () async {
    final connection = _FakeConnection();
    final store = _MemoryStore();
    final repository = AfddMqttRepository(connection: connection, store: store);

    final registration =
        repository.registerDevice('8605210573045640', '2553000025');
    await connection.subscriptionRequested.future;
    connection.rejectSubscription();

    await expectLater(registration, throwsA(isA<StateError>()));
    expect(store.devices, isEmpty);
  });
}

class _FakeConnection implements AfddMqttConnection {
  final _messageController = StreamController<AfddMqttPacket>.broadcast();
  final _stateController =
      StreamController<AfddMqttConnectionState>.broadcast();
  final subscriptionRequested = Completer<void>();
  Completer<void>? _subscription;

  @override
  Stream<AfddMqttPacket> get messages => _messageController.stream;

  @override
  Stream<AfddMqttConnectionState> get connectionStates =>
      _stateController.stream;

  @override
  Future<void> connect() async {}

  @override
  Future<void> subscribe(String topic) {
    _subscription = Completer<void>();
    subscriptionRequested.complete();
    return _subscription!.future;
  }

  void acknowledgeSubscription() => _subscription!.complete();

  void rejectSubscription() =>
      _subscription!.completeError(StateError('Subscription rejected'));

  @override
  void close() {
    _messageController.close();
    _stateController.close();
  }
}

class _MemoryStore implements AfddDeviceStore {
  List<AfddDevice> devices = [];

  @override
  Future<List<AfddDevice>> load() async => [...devices];

  @override
  Future<void> save(List<AfddDevice> devices) async {
    this.devices = [...devices];
  }
}
