import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../screens/role_selector_screen.dart';
import '../services/auth_repository.dart';
import '../services/auth_session_store.dart';
import 'afdd_add_device_dialog.dart';
import 'afdd_breaker_icon.dart';
import 'afdd_mqtt_repository.dart';
import '../widgets/personal_account_view.dart';

const _afddTeal = Color(0xff00796f);
const _deviceOfflineAfter = Duration(minutes: 3);

class AfddMqttScreen extends StatefulWidget {
  final AuthUser user;
  final AfddMqttRepository? repository;
  final AuthSessionStore sessionStore;

  const AfddMqttScreen(
      {super.key,
      required this.user,
      this.repository,
      this.sessionStore = const DeviceAuthSessionStore()});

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
  String? selectedLocation;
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
            automaticallyImplyLeading: false,
            title: const Text('Dreamhome'),
            actions: [
              IconButton(
                tooltip: 'Kết nối lại',
                onPressed: connecting ? null : _connect,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Cảnh báo',
                onPressed: () => setState(() => tab = 2),
                icon: Badge.count(
                  count: alarms.value.length,
                  isLabelVisible: alarms.value.isNotEmpty,
                  child: const Icon(Icons.notifications_none),
                ),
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
              child: RefreshIndicator(
                onRefresh: _connect,
                child: ListView(
                  key: ValueKey(tab),
                  physics: const AlwaysScrollableScrollPhysics(),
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
              ),
            ),
          ]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (index) => setState(() => tab = index),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined), label: 'Nhà'),
              NavigationDestination(
                  icon: Icon(Icons.electrical_services), label: 'Thiết bị'),
              NavigationDestination(
                  icon: Icon(Icons.notifications_active_outlined),
                  label: 'Cảnh báo'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), label: 'Cá nhân'),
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
    final allNormal = devices.isNotEmpty &&
        devices.every((device) =>
            _isOnline(device) && statuses[device.key] == AfddArcStatus.normal);
    final safetyColor = activeAlerts.isNotEmpty
        ? Colors.red.shade800
        : allNormal
            ? _afddTeal
            : Colors.orange.shade800;
    final safetyIcon = activeAlerts.isNotEmpty
        ? Icons.warning_amber_rounded
        : allNormal
            ? Icons.verified_user_rounded
            : Icons.shield_outlined;
    final safetyTitle = activeAlerts.isNotEmpty
        ? 'ĐANG PHÁT HIỆN HỒ QUANG'
        : allNormal
            ? 'HỆ THỐNG ĐANG HOẠT ĐỘNG BÌNH THƯỜNG'
            : devices.isEmpty
                ? 'CHƯA KHAI BÁO THIẾT BỊ'
                : 'CHƯA ĐỦ DỮ LIỆU ĐỂ ĐÁNH GIÁ';
    final offlineCount = devices.where((device) => !_isOnline(device)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('An toàn điện trong nhà',
            style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: _afddTeal)),
        const SizedBox(height: 12),
        Card(
          color: safetyColor.withValues(alpha: .08),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(safetyIcon, color: safetyColor, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        safetyTitle,
                        style: TextStyle(
                          color: safetyColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${activeAlerts.length} cảnh báo hồ quang · '
                        '${devices.length} thiết bị · $offlineCount mất kết nối',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (!allNormal)
                        const Text(
                          'Mất kết nối hoặc thiếu dữ liệu không đồng nghĩa với an toàn.',
                          style: TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text('${devices.length} thiết bị')),
            Chip(label: Text('${activeAlerts.length} cảnh báo')),
            Chip(label: Text('$offlineCount mất kết nối')),
          ],
        ),
        if (activeAlerts.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Cảnh báo hiện tại',
              style: TextStyle(fontWeight: FontWeight.w700)),
          for (final device in activeAlerts) _deviceCard(device),
        ],
        const SizedBox(height: 8),
        const Text('Nhánh bảo vệ AFDD theo phòng',
            style: TextStyle(fontWeight: FontWeight.w700)),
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
              const Expanded(
                child: Text('Thiết bị trong nhà',
                    style: TextStyle(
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
          if (devices.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _locationChip(null, 'Tất cả'),
                  for (final location in _locations)
                    _locationChip(location, _locationLabel(location)),
                ],
              ),
            ),
          if (devices.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có thiết bị. Nhập IMEI và ID để đăng ký.'),
              ),
            ),
          for (final device in devices.where((device) =>
              selectedLocation == null || device.location == selectedLocation))
            _deviceCard(device),
          if (selectedLocation != null &&
              !devices.any((device) => device.location == selectedLocation))
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Vị trí này chưa có thiết bị.'),
            ),
        ],
      );

  List<String> get _locations =>
      devices.map((device) => device.location).toSet().toList()..sort();

  String _locationLabel(String location) =>
      location == AfddDevice.unselectedLocation ? 'Chưa đặt vị trí' : location;

  Widget _locationChip(String? location, String label) => Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selectedLocation == location,
          onSelected: (_) => setState(() => selectedLocation = location),
        ),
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
    final needsAttention = devices
        .where((device) =>
            !activeAlerts.any((active) => active.key == device.key) &&
            (!_isOnline(device) ||
                statuses[device.key] == null ||
                statuses[device.key] == AfddArcStatus.unknown))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Cảnh báo hiện tại',
            style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: _afddTeal)),
        if (activeAlerts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có cảnh báo phóng hồ quang đang hoạt động.'),
            ),
          ),
        for (final device in activeAlerts) _deviceCard(device),
        const SizedBox(height: 12),
        const Text('Thiết bị cần kiểm tra',
            style: TextStyle(fontWeight: FontWeight.w700)),
        if (needsAttention.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Không có thiết bị mất kết nối hoặc thiếu dữ liệu.'),
            ),
          ),
        for (final device in needsAttention) _deviceCard(device),
        const SizedBox(height: 8),
        const Text(
          'Thiết bị mất kết nối hoặc thiếu dữ liệu không đồng nghĩa với an toàn.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _account() => PersonalAccountView(
        displayName: widget.user.displayName,
        accountType: widget.user.accountType.label,
        sections: [
          PersonalAccountSection(
            title: 'Quản lý thiết bị',
            icon: Icons.devices_other_outlined,
            children: [
              ListTile(
                leading: const Icon(Icons.meeting_room_outlined),
                title: const Text('Quản lý thiết bị và vị trí'),
                subtitle: const Text(
                    'Lọc thiết bị theo phòng và cập nhật vị trí lắp đặt.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() {
                  selectedLocation = null;
                  tab = 1;
                }),
              ),
              ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('Khai báo thiết bị AFDD'),
                onTap: _addDevice,
              ),
            ],
          ),
          PersonalAccountSection(
            title: 'Tài khoản',
            icon: Icons.manage_accounts_outlined,
            children: [
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Đăng xuất'),
                onTap: () async {
                  try {
                    await widget.sessionStore.clearSession();
                  } on Exception catch (error) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content:
                            Text('Không thể xóa phiên đăng nhập: $error')));
                    return;
                  }
                  if (!mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                        builder: (_) => RoleSelectorScreen(
                            sessionStore: widget.sessionStore)),
                    (_) => false,
                  );
                },
              ),
            ],
          ),
        ],
      );

  Future<void> _editLocation(AfddDevice device) async {
    final location = await showDialog<String>(
      context: context,
      builder: (_) => EditAfddLocationDialog(initialLocation: device.location),
    );
    if (location == null || location == device.location || !mounted) return;
    try {
      final updated = await repository.updateDeviceLocation(device, location);
      if (!mounted) return;
      setState(() {
        final index = devices.indexWhere((saved) => saved.key == device.key);
        if (index >= 0) devices[index] = updated;
        if (selectedLocation == device.location) {
          selectedLocation = updated.location;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật vị trí thiết bị.')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể cập nhật vị trí: $exception')),
      );
    }
  }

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
              Text(
                  'Dữ liệu nhận lúc: ${lastMessageAt[device.key]?.toLocal() ?? 'Chưa có dữ liệu'}'),
              if (telemetry != null) ...[
                Text('Thời gian thiết bị: ${telemetry.time ?? 'Chưa có'}'),
                Text('Sự kiện: ${telemetry.event}'),
                Text('Giá trị: ${telemetry.value}'),
              ],
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _editLocation(device);
            },
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: const Text('Đổi vị trí'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }
}
