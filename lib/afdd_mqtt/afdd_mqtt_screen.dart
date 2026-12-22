import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../screens/role_selector_screen.dart';
import '../services/auth_repository.dart';
import 'afdd_add_device_dialog.dart';
import 'afdd_breaker_icon.dart';
import 'afdd_mqtt_repository.dart';

const _afddTeal = Color(0xff00796f);
const _deviceOfflineAfter = Duration(minutes: 3);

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
  final Map<String, DateTime> lastMessageAt = {};
  final Set<String> subscribedTopics = {};
  StreamSubscription<AfddMqttPacket>? messageSubscription;
  StreamSubscription<AfddMqttConnectionState>? connectionSubscription;
  Timer? staleStatusTimer;
  AfddMqttConnectionState connectionState =
      AfddMqttConnectionState.disconnected;
  String? error;
  bool connecting = false;
  int tab = 0;
  final alarms = ValueNotifier<List<AfddDevice>>([]);
  bool showingAlarm = false;

  Future<void> _showAlarm() async {
    if (showingAlarm) return;
    showingAlarm = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => ValueListenableBuilder<List<AfddDevice>>(
          valueListenable: alarms,
          builder: (_, active, child) => AlertDialog(
            scrollable: true,
            icon: Icon(
                active.isEmpty ? Icons.check_circle : Icons.warning_rounded,
                size: 48,
                color: active.isEmpty ? _afddTeal : Colors.red.shade800),
            title: Text(active.isEmpty
                ? 'Cảnh báo đã kết thúc'
                : 'Phát hiện phóng hồ quang'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final device in active)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('${device.location} · AFDD ${device.deviceId}',
                        style: const TextStyle(fontWeight: FontWeight.bold))),
            ]),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Đã xem')),
            ],
          ),
        ),
      );
    } finally {
      showingAlarm = false;
    }
  }

  @override
  void initState() {
    super.initState();
    messageSubscription = repository.messages.listen(
      _handleMessage,
      onError: (Object exception) {
        if (mounted)
          setState(
              () => error = 'Không thể cập nhật thiết bị. Vui lòng thử lại.');
      },
    );
    connectionSubscription = repository.connectionStates.listen((state) {
      if (mounted) setState(() => connectionState = state);
    });
    staleStatusTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_initialize());
  }

  @override
  void dispose() {
    messageSubscription?.cancel();
    connectionSubscription?.cancel();
    staleStatusTimer?.cancel();
    alarms.dispose();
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
      if (mounted)
        setState(
            () => error = 'Không thể cập nhật thiết bị. Vui lòng thử lại.');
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
          if (mounted)
            setState(
                () => error = 'Không thể cập nhật thiết bị. Vui lòng thử lại.');
        }
      }
    } on MissingAfddConfiguration {
      if (mounted)
        setState(() => error = 'Bản cài đặt thiếu cấu hình kết nối thiết bị.');
    } catch (_) {
      if (mounted)
        setState(() => error = 'Không thể kết nối. Kiểm tra mạng và thử lại.');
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
      final previous = statuses[device.key];
      setState(() {
        latest[device.key] = telemetry;
        lastMessageAt[device.key] = DateTime.now();
        final nextStatus = telemetry.arcStatus;
        if (nextStatus != null) statuses[device.key] = nextStatus;
        error = null;
      });
      if (telemetry.arcStatus != null && previous != telemetry.arcStatus) {
        alarms.value = devices
            .where((d) => statuses[d.key] == AfddArcStatus.arcing)
            .toList();
        if (telemetry.arcStatus == AfddArcStatus.arcing)
          unawaited(_showAlarm());
      }
    } on FormatException {
      setState(() => error = 'Không đọc được dữ liệu thiết bị.');
    }
  }

  Future<void> _addDevice() async {
    final result = await showDialog<AfddRegistration>(
      context: context,
      builder: (_) => const AddAfddDeviceDialog(),
    );
    if (result == null || !mounted) return;

    try {
      final device = await repository.registerDevice(
        result.imei,
        result.deviceId,
        location: result.location,
      );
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
      setState(() => error = 'Không thể cập nhật thiết bị. Vui lòng thử lại.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(exception is FormatException
                ? exception.message
                : 'Không thể khai báo thiết bị. Vui lòng thử lại.')),
      );
    }
  }

  String _status(AfddDevice device) => switch (statuses[device.key]) {
        AfddArcStatus.arcing => 'Phát hiện phóng hồ quang',
        AfddArcStatus.normal => 'Không phát hiện phóng hồ quang',
        _ => 'Chưa có dữ liệu',
      };

  bool _isOnline(AfddDevice device) {
    final receivedAt = lastMessageAt[device.key];
    return connectionState == AfddMqttConnectionState.connected &&
        receivedAt != null &&
        DateTime.now().difference(receivedAt) <= _deviceOfflineAfter;
  }

  String _connectionLabel(AfddDevice device) {
    if (_isOnline(device)) return 'Đang kết nối';
    if (lastMessageAt[device.key] == null) return 'Chưa nhận dữ liệu';
    return 'Mất kết nối';
  }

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
          body: Column(children: [
            if (alarms.value.isNotEmpty)
              Material(
                  color: const Color(0xffb42318),
                  child: ListTile(
                    textColor: Colors.white,
                    iconColor: Colors.white,
                    leading: const Icon(Icons.warning_rounded),
                    title: Text(
                        'Cảnh báo hồ quang · ${alarms.value.length} thiết bị'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => setState(() => tab = 2),
                  )),
            Expanded(
                child: ListView(
              key: ValueKey(tab),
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
            )),
          ]),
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
    final text = switch (connectionState) {
      AfddMqttConnectionState.connected => 'Đã kết nối',
      AfddMqttConnectionState.connecting => 'Đang kết nối…',
      AfddMqttConnectionState.reconnecting => 'Đang kết nối lại…',
      AfddMqttConnectionState.disconnected => 'Mất kết nối',
    };
    return Card(
      child: ListTile(
        leading: Icon(
          connected ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
          color: connected ? _afddTeal : Colors.blueGrey,
        ),
        title: Text(text),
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
    final activeAlerts = alarms.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Giám sát AFDD',
            style: const TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: _afddTeal)),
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
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: _afddTeal)),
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
          leading: AfddBreakerIcon(
            online: _isOnline(device),
            status: statuses[device.key] ?? AfddArcStatus.unknown,
          ),
          title: Text('AFDD ${device.deviceId}',
              style: const TextStyle(
                  color: Color(0xff164363), fontWeight: FontWeight.w800)),
          subtitle:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${device.location} · ${_connectionLabel(device)}'),
            Text(_status(device),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: statuses[device.key] == AfddArcStatus.arcing
                        ? const Color(0xffb42318)
                        : _isOnline(device)
                            ? _afddTeal
                            : Colors.blueGrey.shade700)),
            Text('Cập nhật: ${latest[device.key]?.time ?? 'Chưa có dữ liệu'}',
                style: const TextStyle(fontSize: 13, color: Color(0xff51677a))),
          ]),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showDeviceDetails(device),
        ),
      );

  Widget _alerts() {
    final activeAlerts = alarms.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cảnh báo hiện tại',
            style: const TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: _afddTeal)),
        if (activeAlerts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có cảnh báo phóng hồ quang đang hoạt động.'),
            ),
          ),
        for (final device in activeAlerts) _deviceCard(device),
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
              Text('Kết nối: ${_connectionLabel(device)}'),
              Text('Vị trí: ${device.location}'),
              Text('IMEI: ${device.imei}'),
              if (telemetry != null)
                Text('Cập nhật: ${telemetry.time ?? 'Chưa có thời gian'}'),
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
