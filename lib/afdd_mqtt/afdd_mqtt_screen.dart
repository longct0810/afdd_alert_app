import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../screens/role_selector_screen.dart';
import '../services/auth_repository.dart';
import 'afdd_mqtt_repository.dart';

const _afddTeal = Color(0xff126b64);

class AfddMqttScreen extends StatefulWidget {
  final AuthUser user;
  final AfddMqttRepository? repository;

  const AfddMqttScreen({super.key, required this.user, this.repository});

  @override
  State<AfddMqttScreen> createState() => _AfddMqttScreenState();
}

class _AfddMqttScreenState extends State<AfddMqttScreen> {
  late final AfddMqttRepository repository = widget.repository ??
      AfddMqttRepository(
        connection: MqttTcpAfddConnection(
          username: AfddMqttConfig.username,
          password: AfddMqttConfig.password,
        ),
        store: SharedPreferencesAfddDeviceStore(),
      );
  final List<AfddDevice> devices = [];
  final Map<String, AfddTelemetry> latest = {};
  final Map<String, AfddArcStatus> statuses = {};
  final Set<String> subscribedTopics = {};
  StreamSubscription<AfddMqttPacket>? messageSubscription;
  StreamSubscription<AfddMqttConnectionState>? connectionSubscription;
  AfddMqttConnectionState connectionState =
      AfddMqttConnectionState.disconnected;
  String? error;
  bool connecting = false;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    messageSubscription = repository.messages.listen(
      _handleMessage,
      onError: (Object exception) {
        if (mounted) setState(() => error = exception.toString());
      },
    );
    connectionSubscription = repository.connectionStates.listen((state) {
      if (mounted) setState(() => connectionState = state);
    });
    unawaited(_initialize());
  }

  @override
  void dispose() {
    messageSubscription?.cancel();
    connectionSubscription?.cancel();
    repository.close();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final savedDevices = await repository.loadDevices();
      if (!mounted) return;
      setState(() {
        devices
          ..clear()
          ..addAll(savedDevices);
      });
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString());
      return;
    }

    await _connect();
  }

  Future<void> _connect() async {
    if (connecting) return;
    setState(() {
      connecting = true;
      error = null;
    });
    try {
      await repository.connect();
      for (final device in devices) {
        if (subscribedTopics.contains(device.topic)) continue;
        try {
          await repository.subscribeSaved(device);
          subscribedTopics.add(device.topic);
        } catch (exception) {
          if (mounted) setState(() => error = exception.toString());
        }
      }
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString());
    } finally {
      if (mounted) setState(() => connecting = false);
    }
  }

  void _handleMessage(AfddMqttPacket packet) {
    if (!mounted) return;
    final device =
        devices.where((saved) => saved.topic == packet.topic).firstOrNull;
    if (device == null) return;
    try {
      final telemetry = AfddTelemetry.parse(packet.payload);
      if (telemetry.imei != device.imei ||
          telemetry.deviceId != device.deviceId) {
        throw const FormatException(
            'IMEI hoặc số công tơ trong payload không khớp thiết bị đã đăng ký.');
      }
      setState(() {
        latest[device.key] = telemetry;
        final nextStatus = telemetry.arcStatus;
        if (nextStatus != null) statuses[device.key] = nextStatus;
        error = null;
      });
    } on FormatException catch (exception) {
      setState(() => error = exception.message);
    }
  }

  Future<void> _addDevice() async {
    final formKey = GlobalKey<FormState>();
    final imeiController = TextEditingController();
    final idController = TextEditingController();
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Khai báo thiết bị AFDD'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: imeiController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'IMEI'),
                validator: _validateDigits,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: idController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'ID thiết bị / số công tơ'),
                validator: _validateDigits,
              ),
              const SizedBox(height: 8),
              const Text(
                  'Ứng dụng sẽ đăng ký topic HES/AMI/{IMEI}/{ID thiết bị}.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(
                dialogContext,
                (imeiController.text.trim(), idController.text.trim()),
              );
            },
            child: const Text('Đăng ký'),
          ),
        ],
      ),
    );
    imeiController.dispose();
    idController.dispose();
    if (result == null || !mounted) return;

    try {
      final device = await repository.registerDevice(result.$1, result.$2);
      if (!mounted) return;
      setState(() {
        devices.add(device);
        subscribedTopics.add(device.topic);
        error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Khai báo thiết bị thành công.')),
      );
    } catch (exception) {
      if (!mounted) return;
      setState(() => error = exception.toString());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể khai báo thiết bị: $exception')),
      );
    }
  }

  String? _validateDigits(String? value) {
    if (value == null || value.trim().isEmpty) return 'Vui lòng nhập giá trị';
    if (!RegExp(r'^\d+$').hasMatch(value.trim())) {
      return 'Chỉ nhập chuỗi số';
    }
    return null;
  }

  String _status(AfddDevice device) => switch (statuses[device.key]) {
        AfddArcStatus.arcing => 'Phát hiện phóng hồ quang',
        AfddArcStatus.normal => 'Không phát hiện phóng hồ quang',
        _ => 'Chưa có dữ liệu',
      };

  Color _statusColor(AfddDevice device) => switch (statuses[device.key]) {
        AfddArcStatus.arcing => Colors.red,
        AfddArcStatus.normal => _afddTeal,
        _ => Colors.blueGrey,
      };

  @override
  Widget build(BuildContext context) => Theme(
        data: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: _afddTeal,
            surface: const Color(0xfff4f8f7),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: _afddTeal,
            foregroundColor: Colors.white,
          ),
          cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
        ),
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Dreamhome'),
            actions: [
              IconButton(
                tooltip: 'Kết nối lại',
                onPressed: connecting ? null : _connect,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Khai báo thiết bị',
                onPressed: _addDevice,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _connectionCard(),
              if (error != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: const Color(0xffffeeee),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (tab == 0) _overview(),
              if (tab == 1) _deviceList(),
              if (tab == 2) _alerts(),
              if (tab == 3) _account(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (index) => setState(() => tab = index),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined), label: 'Tổng quan'),
              NavigationDestination(
                  icon: Icon(Icons.electrical_services), label: 'Thiết bị'),
              NavigationDestination(
                  icon: Icon(Icons.notifications_none), label: 'Cảnh báo'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), label: 'Tài khoản'),
            ],
          ),
        ),
      );

  Widget _connectionCard() {
    final connected = connectionState == AfddMqttConnectionState.connected;
    final text = !AfddMqttConfig.isConfigured
        ? 'Thiếu cấu hình tài khoản MQTT'
        : switch (connectionState) {
            AfddMqttConnectionState.connected => 'Đã kết nối MQTT',
            AfddMqttConnectionState.connecting => 'Đang kết nối MQTT…',
            AfddMqttConnectionState.reconnecting => 'Đang kết nối lại MQTT…',
            AfddMqttConnectionState.disconnected => 'Mất kết nối MQTT',
          };
    return Card(
      child: ListTile(
        leading: Icon(
          connected ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
          color: connected ? _afddTeal : Colors.blueGrey,
        ),
        title: Text(text),
        subtitle: const Text('${AfddMqttConfig.host}:${AfddMqttConfig.port}'),
        trailing: connecting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : null,
      ),
    );
  }

  Widget _overview() {
    final activeAlerts = devices
        .where((device) => statuses[device.key] == AfddArcStatus.arcing)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Giám sát AFDD', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(
              activeAlerts.isEmpty
                  ? Icons.shield_outlined
                  : Icons.warning_amber_rounded,
              color: activeAlerts.isEmpty ? _afddTeal : Colors.red,
            ),
            title: Text(activeAlerts.isEmpty
                ? devices.isEmpty
                    ? 'Chưa khai báo thiết bị AFDD'
                    : 'Không có cảnh báo phóng hồ quang đang hoạt động'
                : '${activeAlerts.length} thiết bị phát hiện phóng hồ quang'),
            subtitle: const Text(
                'Trạng thái cập nhật trực tiếp từ topic MQTT của thiết bị.'),
          ),
        ),
        const SizedBox(height: 8),
        Text('${devices.length} thiết bị đã khai báo'),
        const SizedBox(height: 8),
        for (final device in devices) _deviceCard(device),
        if (devices.isEmpty)
          OutlinedButton.icon(
            onPressed: _addDevice,
            icon: const Icon(Icons.add),
            label: const Text('Khai báo thiết bị'),
          ),
      ],
    );
  }

  Widget _deviceList() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Thiết bị trong nhà',
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              TextButton.icon(
                onPressed: _addDevice,
                icon: const Icon(Icons.add),
                label: const Text('Khai báo'),
              ),
            ],
          ),
          if (devices.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có thiết bị. Nhập IMEI và ID để đăng ký.'),
              ),
            ),
          for (final device in devices) _deviceCard(device),
        ],
      );

  Widget _deviceCard(AfddDevice device) => Card(
        child: ListTile(
          leading: Icon(Icons.shield_outlined, color: _statusColor(device)),
          title: Text('AFDD ${device.deviceId}'),
          subtitle: Text(
            '${_status(device)}\n'
            'IMEI: ${device.imei}\n'
            'Cập nhật: ${latest[device.key]?.time ?? 'Chưa có dữ liệu'}',
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showDeviceDetails(device),
        ),
      );

  Widget _alerts() {
    final activeAlerts = devices
        .where((device) => statuses[device.key] == AfddArcStatus.arcing)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cảnh báo hiện tại',
            style: Theme.of(context).textTheme.titleLarge),
        if (activeAlerts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có cảnh báo phóng hồ quang đang hoạt động.'),
            ),
          ),
        for (final device in activeAlerts) _deviceCard(device),
        const SizedBox(height: 12),
        const Text(
            'C_53_99 với value START là phát hiện hồ quang; STOP là hết hồ quang.'),
      ],
    );
  }

  Widget _account() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(widget.user.displayName),
              subtitle: Text(widget.user.accountType.label),
            ),
          ),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Thông tin và cảnh báo AFDD được nhận qua MQTT TCP. Thiết bị được khai báo thành công sau khi broker xác nhận đăng ký topic.'),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Đăng xuất'),
            onTap: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const RoleSelectorScreen()),
              (_) => false,
            ),
          ),
        ],
      );

  Future<void> _showDeviceDetails(AfddDevice device) async {
    final telemetry = latest[device.key];
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('AFDD ${device.deviceId}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Trạng thái: ${_status(device)}'),
              Text('IMEI: ${device.imei}'),
              Text('Topic: ${device.topic}'),
              if (telemetry != null) ...[
                const Divider(),
                Text('Sự kiện: ${telemetry.event}'),
                Text('Giá trị: ${telemetry.value}'),
                Text('Thời gian: ${telemetry.time ?? 'Không có'}'),
                const SizedBox(height: 8),
                const Text('Payload mới nhất'),
                SelectableText(
                  const JsonEncoder.withIndent('  ')
                      .convert(jsonDecode(telemetry.rawPayload)),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }
}
