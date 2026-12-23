import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MissingAfddConfiguration implements Exception {
  const MissingAfddConfiguration();
}

class AfddMqttConfig {
  static const host = 'iot.infras.com.vn';
  static const port = 6306;
  static const username = String.fromEnvironment('AFDD_MQTT_USERNAME');
  static const password = String.fromEnvironment('AFDD_MQTT_PASSWORD');

  static bool get isConfigured =>
      username.trim().isNotEmpty && password.isNotEmpty;
}

class AfddDevice {
  static const unselectedLocation = 'Chưa chọn vị trí';

  final String imei;
  final String deviceId;
  final String location;

  const AfddDevice({
    required this.imei,
    required this.deviceId,
    this.location = unselectedLocation,
  });

  factory AfddDevice.fromInput(
    String imei,
    String deviceId, {
    String location = unselectedLocation,
  }) {
    final normalizedImei = imei.trim();
    final normalizedDeviceId = deviceId.trim();
    final normalizedLocation = location.trim();
    if (!RegExp(r'^\d+$').hasMatch(normalizedImei)) {
      throw const FormatException('IMEI chỉ được chứa chữ số.');
    }
    if (!RegExp(r'^\d+$').hasMatch(normalizedDeviceId)) {
      throw const FormatException('ID thiết bị chỉ được chứa chữ số.');
    }
    if (normalizedLocation.isEmpty) {
      throw const FormatException('Vui lòng chọn vị trí lắp đặt.');
    }
    return AfddDevice(
      imei: normalizedImei,
      deviceId: normalizedDeviceId,
      location: normalizedLocation,
    );
  }

  factory AfddDevice.fromJson(Map<String, dynamic> json) => AfddDevice(
        imei: json['imei'] as String,
        deviceId: json['deviceId'] as String,
        location: json['location'] as String? ?? unselectedLocation,
      );

  String get topic => 'HES/AMI/$imei/$deviceId';
  String get key => topic;

  Map<String, String> toJson() =>
      {'imei': imei, 'deviceId': deviceId, 'location': location};
}

enum AfddArcStatus { unknown, arcing, normal }

class AfddTelemetry {
  final String imei;
  final String deviceId;
  final String event;
  final String value;
  final String? time;
  final String rawPayload;

  const AfddTelemetry({
    required this.imei,
    required this.deviceId,
    required this.event,
    required this.value,
    required this.rawPayload,
    this.time,
  });

  factory AfddTelemetry.parse(String payload) {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Payload MQTT phải là một đối tượng JSON.');
    }
    final imei = decoded['imei'];
    final deviceId = decoded['socongto'];
    final event = decoded['sukien'];
    final value = decoded['value'];
    final time = decoded['time'];
    if (imei == null ||
        deviceId == null ||
        event is! String ||
        value is! String) {
      throw const FormatException(
          'Payload MQTT thiếu trường thiết bị hoặc sự kiện.');
    }
    return AfddTelemetry(
      imei: imei.toString(),
      deviceId: deviceId.toString(),
      event: event,
      value: value,
      time: time?.toString(),
      rawPayload: payload,
    );
  }

  AfddArcStatus? get arcStatus {
    if (event != 'C_53_99') return null;
    final normalizedValue = value.trim().toUpperCase();
    if (normalizedValue.startsWith('START')) return AfddArcStatus.arcing;
    if (normalizedValue.startsWith('STOP')) return AfddArcStatus.normal;
    return null;
  }
}

class AfddMqttPacket {
  final String topic;
  final String payload;

  const AfddMqttPacket(this.topic, this.payload);
}

enum AfddMqttConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting
}

abstract interface class AfddMqttConnection {
  Stream<AfddMqttPacket> get messages;
  Stream<AfddMqttConnectionState> get connectionStates;
  Future<void> connect();
  Future<void> subscribe(String topic);
  void close();
}

class MqttTcpAfddConnection implements AfddMqttConnection {
  final String username;
  final String password;
  final _messages = StreamController<AfddMqttPacket>.broadcast();
  final _connectionStates =
      StreamController<AfddMqttConnectionState>.broadcast();
  final Map<String, Completer<void>> _pendingSubscriptions = {};

  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updates;
  bool _closed = false;

  MqttTcpAfddConnection({
    required this.username,
    required this.password,
  });

  static String clientIdentifier(DateTime timestamp) =>
      'afdd-${timestamp.microsecondsSinceEpoch.toRadixString(36)}';

  @override
  Stream<AfddMqttPacket> get messages => _messages.stream;

  @override
  Stream<AfddMqttConnectionState> get connectionStates =>
      _connectionStates.stream;

  @override
  Future<void> connect() async {
    if (_closed) throw StateError('MQTT connection đã được đóng.');
    var login = username;
    var secret = password;
    // Flutter run on Android uses the local debug asset unless defines are supplied.
    if (kDebugMode &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        login.isEmpty &&
        secret.isEmpty) {
      try {
        final config =
            jsonDecode(await rootBundle.loadString('afdd.local.json'));
        login = config['AFDD_MQTT_USERNAME'] as String;
        secret = config['AFDD_MQTT_PASSWORD'] as String;
      } catch (_) {
        throw const MissingAfddConfiguration();
      }
      if (_closed) return;
    }
    if (login.trim().isEmpty || secret.isEmpty) {
      throw const MissingAfddConfiguration();
    }
    if (_client?.connectionStatus?.state == MqttConnectionState.connected) {
      return;
    }

    _connectionStates.add(AfddMqttConnectionState.connecting);
    final client = MqttServerClient.withPort(
      AfddMqttConfig.host,
      clientIdentifier(DateTime.now()),
      AfddMqttConfig.port,
    )
      ..keepAlivePeriod = 30
      ..connectionTimeout = 10000
      ..autoReconnect = true
      ..logging(on: false)
      ..onDisconnected = () {
        _emitConnectionState(AfddMqttConnectionState.disconnected);
      }
      ..onAutoReconnect = () {
        _emitConnectionState(AfddMqttConnectionState.reconnecting);
      }
      ..onAutoReconnected = () {
        _emitConnectionState(AfddMqttConnectionState.connected);
      };

    _client = client;
    try {
      final status = await client.connect(login, secret);
      if (_closed) {
        client.disconnect();
        return;
      }
      if (status?.state != MqttConnectionState.connected) {
        client.disconnect();
        throw StateError('Broker MQTT từ chối kết nối.');
      }
      client.onSubscribed = (topic) {
        _pendingSubscriptions[topic]?.complete();
      };
      client.onSubscribeFail = (topic) {
        final pending = _pendingSubscriptions[topic];
        if (pending != null && !pending.isCompleted) {
          pending.completeError(
            StateError('Broker MQTT từ chối đăng ký topic $topic.'),
          );
        }
      };
      _updates = client.updates?.listen((batch) {
        for (final message in batch) {
          final payload = message.payload;
          if (payload is! MqttPublishMessage) continue;
          try {
            if (!_messages.isClosed) {
              _messages.add(AfddMqttPacket(
                message.topic,
                utf8.decode(payload.payload.message),
              ));
            }
          } on FormatException catch (error, stackTrace) {
            if (!_messages.isClosed) {
              _messages.addError(
                FormatException('Payload MQTT không phải UTF-8 hợp lệ: $error'),
                stackTrace,
              );
            }
          }
        }
      });
      _emitConnectionState(AfddMqttConnectionState.connected);
    } catch (_) {
      _emitConnectionState(AfddMqttConnectionState.disconnected);
      rethrow;
    }
  }

  void _emitConnectionState(AfddMqttConnectionState state) {
    if (!_connectionStates.isClosed) _connectionStates.add(state);
  }

  @override
  Future<void> subscribe(String topic) async {
    final client = _client;
    if (client?.connectionStatus?.state != MqttConnectionState.connected) {
      throw StateError('Chưa kết nối tới MQTT broker.');
    }
    if (_pendingSubscriptions.containsKey(topic)) {
      throw StateError('Đang chờ xác nhận đăng ký topic $topic.');
    }
    final acknowledged = Completer<void>();
    _pendingSubscriptions[topic] = acknowledged;
    try {
      final subscription = client!.subscribe(topic, MqttQos.atLeastOnce);
      if (subscription == null) {
        throw StateError('Không thể gửi yêu cầu đăng ký topic $topic.');
      }
      await acknowledged.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException(
            'Không nhận được xác nhận đăng ký topic $topic từ broker.'),
      );
    } finally {
      _pendingSubscriptions.remove(topic);
    }
  }

  @override
  void close() {
    _closed = true;
    _updates?.cancel();
    _client?.disconnect();
    _messages.close();
    _connectionStates.close();
  }
}

abstract interface class AfddDeviceStore {
  Future<List<AfddDevice>> load();
  Future<void> save(List<AfddDevice> devices);
}

class SharedPreferencesAfddDeviceStore implements AfddDeviceStore {
  static const _key = 'afdd_mqtt_devices';

  @override
  Future<List<AfddDevice>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final records = preferences.getStringList(_key) ?? const <String>[];
    return records
        .map((record) =>
            AfddDevice.fromJson(jsonDecode(record) as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> save(List<AfddDevice> devices) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setStringList(
      _key,
      devices.map((device) => jsonEncode(device.toJson())).toList(),
    );
    if (!saved) {
      throw StateError('Không thể lưu danh sách thiết bị trên thiết bị này.');
    }
  }
}

class AfddMqttRepository {
  final AfddMqttConnection connection;
  final AfddDeviceStore store;

  const AfddMqttRepository({
    required this.connection,
    required this.store,
  });

  Stream<AfddMqttPacket> get messages => connection.messages;
  Stream<AfddMqttConnectionState> get connectionStates =>
      connection.connectionStates;

  Future<List<AfddDevice>> loadDevices() => store.load();
  Future<void> connect() => connection.connect();
  Future<void> subscribeSaved(AfddDevice device) =>
      connection.subscribe(device.topic);

  Future<AfddDevice> registerDevice(
    String imei,
    String deviceId, {
    String location = AfddDevice.unselectedLocation,
  }) async {
    final device = AfddDevice.fromInput(imei, deviceId, location: location);
    final devices = await store.load();
    if (devices.any((saved) => saved.key == device.key)) {
      throw const FormatException('Thiết bị này đã được khai báo.');
    }
    await connection.subscribe(device.topic);
    await store.save([...devices, device]);
    return device;
  }

  Future<AfddDevice> updateDeviceLocation(
    AfddDevice device,
    String location,
  ) async {
    final updated =
        AfddDevice.fromInput(device.imei, device.deviceId, location: location);
    final devices = await store.load();
    final index = devices.indexWhere((saved) => saved.key == device.key);
    if (index < 0) {
      throw StateError('Không tìm thấy thiết bị đã khai báo.');
    }
    devices[index] = updated;
    await store.save(devices);
    return updated;
  }

  void close() => connection.close();
}
