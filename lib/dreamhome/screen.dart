import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../screens/role_selector_screen.dart';
import '../screens/app_shell_screen.dart';
import '../services/auth_repository.dart';
import 'repository.dart';

const homeTeal = Color(0xff126b64);
String homeTime(int? epoch) {
  if (epoch == null) return 'Chưa có dữ liệu';
  final t = DateTime.fromMillisecondsSinceEpoch(epoch).toLocal();
  String pad(int v) => v.toString().padLeft(2, '0');
  return '${pad(t.day)}/${pad(t.month)}/${t.year} ${pad(t.hour)}:${pad(t.minute)}:${pad(t.second)}';
}

Color statusColor(String s) => s == 'Phát hiện hồ quang'
    ? const Color(0xffbb2929)
    : s == 'Bình thường'
        ? homeTeal
        : const Color(0xff626d78);
Widget homePanel(Widget child) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(16), child: child));
Widget homeHeading(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)));
Widget homeStatus(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
        color: statusColor(label).withValues(alpha: .09),
        borderRadius: BorderRadius.circular(10)),
    child: Text(label,
        style: TextStyle(
            color: statusColor(label),
            fontSize: 12,
            fontWeight: FontWeight.w700)));

class DreamhomeScreen extends StatefulWidget {
  final HomeRepository repository;
  final AuthUser? user;
  const DreamhomeScreen({super.key, required this.repository, this.user});
  @override
  State<DreamhomeScreen> createState() => _DreamhomeScreenState();
}

class _DreamhomeScreenState extends State<DreamhomeScreen>
    with WidgetsBindingObserver {
  HomeData? data;
  String? error, homeId, roomId;
  bool loading = false;
  int tab = 0;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  Future<void> load() async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final result = await widget.repository.load();
      if (!mounted) return;
      setState(() {
        data = result;
        error = null;
        if (!result.devices.any((d) => d.homeId == homeId))
          homeId = result.devices.firstOrNull?.homeId;
        if (!result.rooms.any((r) => r.id == roomId && r.homeId == homeId))
          roomId = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String status(HomeDevice d) =>
      d.status(data!.staleSeconds, stale: error != null);
  List<HomeDevice> get devices =>
      data?.devices.where((d) => d.homeId == homeId).toList() ?? [];
  Future<void> open(HomeDevice device) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Theme(
                data: Theme.of(context),
                child: HomeDevicePage(
                    repository: widget.repository,
                    initial: data!,
                    deviceId: device.id,
                    stale: error != null))));
    await load();
  }

  Future<void> rooms() async {
    if (data == null || homeId == null) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Theme(
                data: Theme.of(context),
                child: HomeRoomsPage(
                    repository: widget.repository,
                    initial: data!,
                    homeId: homeId!))));
    await load();
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
              seedColor: homeTeal, surface: const Color(0xfff4f8f7)),
          appBarTheme: const AppBarTheme(
              backgroundColor: homeTeal, foregroundColor: Colors.white),
          cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
          inputDecorationTheme: const InputDecorationTheme(
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white)),
      child: Builder(
          builder: (context) => Scaffold(
                appBar: AppBar(title: const Text('Dreamhome'), actions: [
                  if (widget.repository.demo)
                    const Padding(
                        padding: EdgeInsets.all(12), child: Text('Mô phỏng')),
                  IconButton(
                      tooltip: 'Làm mới',
                      onPressed: loading ? null : load,
                      icon: const Icon(Icons.refresh)),
                  IconButton(
                      tooltip: 'Cảnh báo',
                      onPressed: () => setState(() => tab = 2),
                      icon: Badge.count(
                          count: devices
                              .where((d) => status(d) == 'Phát hiện hồ quang')
                              .length,
                          isLabelVisible: devices
                              .any((d) => status(d) == 'Phát hiện hồ quang'),
                          child: const Icon(Icons.notifications_none)))
                ]),
                body: RefreshIndicator(
                    onRefresh: load,
                    child:
                        ListView(padding: const EdgeInsets.all(16), children: [
                      if (error != null)
                        homePanel(Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(error!,
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                              const Text(
                                  'Chưa xác minh được trạng thái hiện tại.'),
                              TextButton(
                                  onPressed: load, child: const Text('Thử lại'))
                            ])),
                      if (loading && data == null)
                        const Center(child: CircularProgressIndicator()),
                      if (data != null && tab != 3) ...[
                        if (devices.isNotEmpty)
                          DropdownButtonFormField<String>(
                              key: ValueKey(homeId),
                              initialValue: homeId,
                              decoration:
                                  const InputDecoration(labelText: 'Ngôi nhà'),
                              items: {
                                for (final d in data!.devices)
                                  d.homeId: d.homeName
                              }
                                  .entries
                                  .map((e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value,
                                          overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (v) => setState(() {
                                    homeId = v;
                                    roomId = null;
                                  })),
                        if (devices.isEmpty)
                          homePanel(const Text(
                              'Chưa có AFDD được cấp quyền. Liên hệ quản trị viên để liên kết thiết bị với tài khoản.')),
                        if (tab == 0) ...overview(),
                        if (tab == 1) ...deviceList(),
                        if (tab == 2) ...alerts(),
                      ],
                      if (tab == 3) ...account(),
                    ])),
                bottomNavigationBar: NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (i) => setState(() => tab = i),
                    destinations: const [
                      NavigationDestination(
                          icon: Icon(Icons.home_outlined), label: 'Nhà'),
                      NavigationDestination(
                          icon: Icon(Icons.electrical_services),
                          label: 'Thiết bị'),
                      NavigationDestination(
                          icon: Icon(Icons.notifications_active_outlined),
                          label: 'Cảnh báo'),
                      NavigationDestination(
                          icon: Icon(Icons.person_outline), label: 'Cá nhân')
                    ]),
              )));
  List<Widget> overview() => [
        homeHeading('An toàn điện trong nhà'),
        if (devices.any((d) => status(d) == 'Phát hiện hồ quang'))
          ...devices.where((d) => status(d) == 'Phát hiện hồ quang').map((d) =>
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: alertCard(d)))
        else
          homePanel(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.shield_outlined, color: homeTeal, size: 32),
            const SizedBox(height: 8),
            Text(
                devices.isNotEmpty &&
                        devices.every((d) => status(d) == 'Bình thường')
                    ? 'Các AFDD đang báo bình thường'
                    : 'Chưa đủ dữ liệu để đánh giá toàn bộ ngôi nhà',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const Text('Trạng thái dựa trên tín hiệu mới nhất nhận được.')
          ])),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip(label: Text('${devices.length} thiết bị')),
          Chip(
              label: Text(
                  '${devices.where((d) => status(d) == 'Phát hiện hồ quang').length} cảnh báo')),
          Chip(
              label: Text(
                  '${devices.where((d) => status(d) == 'Mất kết nối').length} mất kết nối'))
        ]),
        ...deviceList(),
      ];
  Widget alertCard(HomeDevice d) => Card(
      color: const Color(0xffffeeee),
      child: ListTile(
          leading: const Icon(Icons.warning_amber_rounded, color: Colors.red),
          title: Text('Phát hiện hồ quang · ${data!.name(d)}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(
              '${data!.room(d)?.label ?? 'Chưa đặt phòng'}\n${homeTime(d.signalAt)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => open(d)));
  List<Widget> deviceList() => [
        Row(children: [
          Expanded(child: homeHeading('Thiết bị trong nhà')),
          TextButton.icon(
              onPressed: devices.isEmpty ? null : rooms,
              icon: const Icon(Icons.meeting_room_outlined),
              label: const Text('Quản lý phòng'))
        ]),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final r in [
                null,
                ...data!.rooms.where((r) => r.homeId == homeId)
              ])
                Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                        label: Text(r?.label ?? 'Tất cả'),
                        selected: roomId == r?.id,
                        onSelected: (_) => setState(() => roomId = r?.id)))
            ])),
        const SizedBox(height: 10),
        for (final d in devices
            .where((d) => roomId == null || data!.room(d)?.id == roomId))
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: homePanel(InkWell(
                  onTap: () => open(d),
                  child: Row(children: [
                    Icon(Icons.shield_outlined,
                        size: 34, color: statusColor(status(d))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(data!.name(d),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16)),
                          Text(data!.room(d)?.label ?? 'Chưa đặt phòng'),
                          const SizedBox(height: 6),
                          homeStatus(status(d)),
                          Text('Cập nhật: ${homeTime(d.lastSeen)}',
                              style: const TextStyle(fontSize: 11))
                        ])),
                    const Icon(Icons.chevron_right)
                  ])))),
        if (roomId != null && !devices.any((d) => data!.room(d)?.id == roomId))
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Phòng chưa có thiết bị. Mở thiết bị và chọn Chỉnh sửa thông tin để chuyển vào phòng.')),
      ];
  List<Widget> alerts() => [
        homeHeading('Cảnh báo hiện tại'),
        ...devices
            .where((d) => status(d) == 'Phát hiện hồ quang')
            .map(alertCard),
        if (!devices.any((d) => status(d) == 'Phát hiện hồ quang'))
          homePanel(
              const Text('Chưa có cảnh báo hồ quang từ dữ liệu hiện tại.')),
        const SizedBox(height: 12),
        const Text(
            'Thiết bị mất kết nối hoặc thiếu dữ liệu không đồng nghĩa với an toàn.'),
        for (final d in devices.where((d) =>
            status(d) != 'Bình thường' && status(d) != 'Phát hiện hồ quang'))
          ListTile(
              title: Text(data!.name(d)),
              subtitle: Text(status(d)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(d))
      ];
  List<Widget> account() => [
        homeHeading(widget.user?.displayName ?? 'Trải nghiệm Dreamhome'),
        Text(widget.repository.demo
            ? 'Dữ liệu mẫu · Thay đổi chỉ lưu trong phiên.'
            : 'Tài khoản gia đình · Tên và vị trí được đồng bộ qua máy chủ.'),
        const SizedBox(height: 16),
        ListTile(
            leading: const Icon(Icons.meeting_room_outlined),
            title: const Text('Quản lý phòng'),
            onTap: rooms),
        if (widget.repository.demo)
          ListTile(
              title: const Text('Mở giao diện AFDD cũ'),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AppShellScreen(
                          user: widget.user ??
                              const AuthUser(
                                  id: 'demo',
                                  displayName: 'Khách trải nghiệm',
                                  accountType: MobileAccountType.dreamHome))))),
        ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Đăng xuất'),
            onTap: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const RoleSelectorScreen()),
                (_) => false))
      ];
}

class HomeDevicePage extends StatefulWidget {
  final HomeRepository repository;
  final HomeData initial;
  final String deviceId;
  final bool stale;
  const HomeDevicePage(
      {super.key,
      required this.repository,
      required this.initial,
      required this.deviceId,
      this.stale = false});
  @override
  State<HomeDevicePage> createState() => _HomeDevicePageState();
}

class _HomeDevicePageState extends State<HomeDevicePage>
    with WidgetsBindingObserver {
  late HomeData data = widget.initial;
  late bool stale = widget.stale;
  bool loading = false;
  String? error;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        refresh();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final next = await widget.repository.load();
      if (mounted)
        setState(() {
          data = next;
          stale = false;
          error = null;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          stale = true;
          error = e.toString();
        });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> edit(HomeDevice d) async {
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => Theme(
                data: Theme.of(context),
                child: HomeDeviceEditor(
                    repository: widget.repository, data: data, device: d))));
    if (saved == true) await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final d = data.devices.where((d) => d.id == widget.deviceId).firstOrNull;
    if (d == null)
      return Scaffold(
          appBar: AppBar(title: const Text('Thiết bị')),
          body: const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Thiết bị không còn trong phạm vi được cấp quyền.')));
    final label = d.status(data.staleSeconds, stale: stale), m = data.info(d);
    return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết thiết bị'), actions: [
          IconButton(
              tooltip: 'Làm mới',
              onPressed: loading ? null : refresh,
              icon: const Icon(Icons.refresh)),
          IconButton(
              tooltip: 'Chỉnh sửa thông tin',
              onPressed: () => edit(d),
              icon: const Icon(Icons.edit_outlined))
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          if (widget.repository.demo) const Text('Dữ liệu minh họa'),
          homePanel(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.shield_outlined, color: homeTeal, size: 48),
            homeHeading(data.name(d)),
            Text('Mã thiết bị: ${d.id}'),
            const SizedBox(height: 12),
            homeStatus(label)
          ])),
          if (label == 'Phát hiện hồ quang') ...[
            const SizedBox(height: 12),
            homePanel(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cảnh báo lúc ${homeTime(d.signalAt)}',
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
              Text(m['branch'] as String? ?? 'Chưa đặt nhánh điện giám sát'),
              TextButton(
                  onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                              title: const Text('Khi có cảnh báo hồ quang'),
                              content: const Text(
                                  'Tránh tiếp cận khu vực có khói, lửa hoặc phần điện hở. Không tự đóng điện trở lại khi chưa xác định nguyên nhân. Liên hệ thợ điện có chuyên môn để kiểm tra thiết bị và nhánh điện được cảnh báo.'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Đóng'))
                              ])),
                  child: const Text('Xem hướng dẫn xử lý'))
            ])),
          ],
          homeHeading('Vị trí & phạm vi'),
          homePanel(Column(children: [
            row('Ngôi nhà', d.homeName),
            row('Phòng', data.room(d)?.label ?? 'Chưa đặt phòng'),
            row('Lắp tại', m['installation']),
            row('Giám sát', m['branch']),
            row('Ghi chú', m['notes'])
          ])),
          homeHeading('Kết nối & cập nhật'),
          homePanel(Column(children: [
            row('Trạng thái', label),
            row('Dữ liệu lúc', homeTime(d.lastSeen)),
            row('Tín hiệu hồ quang lúc', homeTime(d.signalAt)),
            if (!d.configured)
              const Text(
                  'Chưa cấu hình tín hiệu hồ quang cho thiết bị. Liên hệ quản trị viên.')
          ])),
          homeHeading('Nhật ký cảnh báo'),
          homePanel(Text(label == 'Phát hiện hồ quang'
              ? '${homeTime(d.signalAt)} · Nhận tín hiệu hồ quang.'
              : 'Chưa có bản ghi lịch sử được cung cấp.')),
          const SizedBox(height: 20),
          FilledButton.icon(
              onPressed: () => edit(d),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Chỉnh sửa thông tin')),
        ]));
  }

  Widget row(String title, Object? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 105, child: Text(title)),
        Expanded(
            child: Text(
                value == null || value.toString().isEmpty
                    ? 'Chưa đặt'
                    : value.toString(),
                style: const TextStyle(fontWeight: FontWeight.w600)))
      ]));
}

class HomeDeviceEditor extends StatefulWidget {
  final HomeRepository repository;
  final HomeData data;
  final HomeDevice device;
  const HomeDeviceEditor(
      {super.key,
      required this.repository,
      required this.data,
      required this.device});
  @override
  State<HomeDeviceEditor> createState() => _HomeDeviceEditorState();
}

class _HomeDeviceEditorState extends State<HomeDeviceEditor> {
  final form = GlobalKey<FormState>();
  late final fields = {
    for (final k in ['name', 'installation', 'branch', 'notes'])
      k: TextEditingController(
          text: (widget.data.info(widget.device)[k] ??
                  (k == 'name' ? widget.device.name : ''))
              .toString())
  };
  late String roomId =
      widget.data.info(widget.device)['roomId'] as String? ?? '';
  late List<HomeRoom> rooms = [...widget.data.rooms];
  bool saving = false;
  String? error;
  @override
  void dispose() {
    for (final c in fields.values) c.dispose();
    super.dispose();
  }

  Future<void> addRoom() async {
    final room = await roomDialog(context, widget.device.homeId, rooms);
    if (room != null && mounted)
      setState(() {
        rooms.add(room);
        roomId = room.id;
      });
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    final settings =
        jsonDecode(jsonEncode(widget.data.settings())) as Map<String, dynamic>;
    settings['rooms'] = rooms.map((r) => r.toJson()).toList();
    (settings['devices'] as Map<String, dynamic>)[widget.device.id] = {
      'roomId': roomId,
      for (final e in fields.entries) e.key: e.value.text.trim()
    };
    try {
      await widget.repository.save(widget.data.revision, settings);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !saving,
      child: Scaffold(
          appBar: AppBar(title: const Text('Thông tin thiết bị')),
          body: Form(
              key: form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Text('Mã thiết bị: ${widget.device.id}'),
                if (widget.repository.demo)
                  const Text('Mô phỏng · Lưu trong phiên'),
                const SizedBox(height: 16),
                field('name', 'Tên thiết bị', 100, required: true),
                const SizedBox(height: 16),
                TextFormField(
                    initialValue: widget.device.homeName,
                    readOnly: true,
                    decoration: const InputDecoration(
                        labelText: 'Ngôi nhà',
                        helperText: 'Theo điểm cấp được gán cho thiết bị.')),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                    key: ValueKey(roomId),
                    initialValue: roomId,
                    decoration:
                        const InputDecoration(labelText: 'Phòng / khu vực'),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                          value: '', child: Text('Chưa đặt phòng')),
                      for (final r in rooms
                          .where((r) => r.homeId == widget.device.homeId))
                        DropdownMenuItem(
                            value: r.id,
                            child:
                                Text(r.label, overflow: TextOverflow.ellipsis))
                    ],
                    onChanged: saving
                        ? null
                        : (v) => setState(() => roomId = v ?? '')),
                TextButton.icon(
                    onPressed: saving ? null : addRoom,
                    icon: const Icon(Icons.add),
                    label: const Text('Tạo phòng mới')),
                field('installation', 'Vị trí lắp đặt', 200),
                const SizedBox(height: 16),
                field('branch', 'Nhánh điện giám sát', 200),
                const SizedBox(height: 16),
                field('notes', 'Ghi chú', 500),
                if (error != null)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(error!,
                          style: const TextStyle(color: Colors.red))),
                const SizedBox(height: 20),
                FilledButton(
                    onPressed: saving ? null : save,
                    child: Text(saving ? 'Đang lưu…' : 'Lưu thay đổi')),
                if (error != null)
                  TextButton(
                      onPressed:
                          saving ? null : () => Navigator.pop(context, true),
                      child: const Text('Đóng và tải lại dữ liệu'))
              ]))));
  Widget field(String key, String label, int max, {bool required = false}) =>
      TextFormField(
          controller: fields[key],
          enabled: !saving,
          maxLength: max,
          maxLines: key == 'notes' ? 3 : 1,
          decoration: InputDecoration(labelText: label, counterText: ''),
          validator: (v) => required && (v == null || v.trim().isEmpty)
              ? 'Vui lòng nhập $label'
              : null);
}

Future<HomeRoom?> roomDialog(
    BuildContext context, String homeId, List<HomeRoom> rooms,
    {HomeRoom? existing}) async {
  final name = TextEditingController(text: existing?.name ?? ''),
      floor = TextEditingController(text: existing?.floor ?? '');
  final form = GlobalKey<FormState>();
  final result = await showDialog<HomeRoom>(
      context: context,
      builder: (context) => AlertDialog(
              title: Text(
                  existing == null ? 'Tạo phòng mới' : 'Đổi tên phòng / tầng'),
              content: Form(
                  key: form,
                  child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                        controller: floor,
                        maxLength: 60,
                        decoration: const InputDecoration(
                            labelText: 'Tầng (không bắt buộc)')),
                    const SizedBox(height: 12),
                    TextFormField(
                        controller: name,
                        maxLength: 80,
                        decoration: const InputDecoration(
                            labelText: 'Tên phòng / khu vực'),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty)
                            return 'Vui lòng nhập tên phòng';
                          if (rooms.any((r) =>
                              r.id != existing?.id &&
                              r.homeId == homeId &&
                              r.floor.toLowerCase() ==
                                  floor.text.trim().toLowerCase() &&
                              r.name.toLowerCase() == v.trim().toLowerCase()))
                            return 'Phòng đã tồn tại ở tầng này';
                          return null;
                        })
                  ]))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Hủy')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(
                            context,
                            HomeRoom(
                                existing?.id ??
                                    'room-${DateTime.now().microsecondsSinceEpoch}',
                                homeId,
                                floor.text.trim(),
                                name.text.trim()));
                    },
                    child: const Text('Lưu'))
              ]));
  // Route transition may still reference these controllers until dialog disposal.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  name.dispose();
  floor.dispose();
  return result;
}

class HomeRoomsPage extends StatefulWidget {
  final HomeRepository repository;
  final HomeData initial;
  final String homeId;
  const HomeRoomsPage(
      {super.key,
      required this.repository,
      required this.initial,
      required this.homeId});
  @override
  State<HomeRoomsPage> createState() => _HomeRoomsPageState();
}

class _HomeRoomsPageState extends State<HomeRoomsPage> {
  late List<HomeRoom> rooms = [...widget.initial.rooms];
  late Map<String, dynamic> metadata =
      jsonDecode(jsonEncode(widget.initial.metadata));
  bool saving = false, changed = false;
  String? error;
  Future<void> edit([HomeRoom? existing]) async {
    final room =
        await roomDialog(context, widget.homeId, rooms, existing: existing);
    if (room != null && mounted)
      setState(() {
        if (existing == null) {
          rooms.add(room);
        } else {
          rooms[rooms.indexOf(existing)] = room;
        }
        changed = true;
      });
  }

  Future<void> remove(HomeRoom room) async {
    final affected = widget.initial.devices
        .where((d) => metadata[d.id]?['roomId'] == room.id)
        .toList();
    final destinations = rooms
        .where((r) => r.homeId == widget.homeId && r.id != room.id)
        .toList();
    String? target;
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: Text('Xóa phòng ${room.name}?'),
                    content: affected.isEmpty
                        ? const Text('Phòng chưa có thiết bị.')
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(
                                'Chọn nơi chuyển ${affected.length} thiết bị trước khi xóa.'),
                            DropdownButtonFormField<String>(
                                isExpanded: true,
                                decoration: const InputDecoration(
                                    labelText: 'Chuyển đến'),
                                items: [
                                  const DropdownMenuItem(
                                      value: '', child: Text('Chưa đặt phòng')),
                                  for (final r in destinations)
                                    DropdownMenuItem(
                                        value: r.id, child: Text(r.label))
                                ],
                                onChanged: (v) => update(() => target = v))
                          ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Hủy')),
                      FilledButton(
                          onPressed: affected.isNotEmpty && target == null
                              ? null
                              : () => Navigator.pop(context, true),
                          child: const Text('Xóa phòng'))
                    ])));
    if (ok == true && mounted)
      setState(() {
        for (final d in affected) {
          metadata[d.id]['roomId'] = target ?? '';
        }
        rooms.remove(room);
        changed = true;
      });
  }

  Future<void> save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.repository.save(widget.initial.revision, {
        'rooms': rooms.map((r) => r.toJson()).toList(),
        'devices': metadata
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !saving,
      child: Scaffold(
          appBar: AppBar(title: const Text('Quản lý phòng')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Thay đổi sẽ đồng bộ sau khi bấm Lưu thay đổi.'),
            const SizedBox(height: 12),
            for (final room in rooms.where((r) => r.homeId == widget.homeId))
              Card(
                  child: ListTile(
                      title: Text(room.label),
                      subtitle: Text(
                          '${widget.initial.devices.where((d) => metadata[d.id]?['roomId'] == room.id).length} thiết bị'),
                      trailing: Wrap(children: [
                        IconButton(
                            tooltip: 'Đổi tên phòng',
                            onPressed: saving ? null : () => edit(room),
                            icon: const Icon(Icons.edit_outlined)),
                        IconButton(
                            tooltip: 'Xóa phòng',
                            onPressed: saving ? null : () => remove(room),
                            icon: const Icon(Icons.delete_outline))
                      ]))),
            OutlinedButton.icon(
                onPressed: saving ? null : () => edit(),
                icon: const Icon(Icons.add),
                label: const Text('Tạo phòng mới')),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: saving || !changed ? null : save,
                child: Text(saving ? 'Đang lưu…' : 'Lưu thay đổi')),
            if (error != null)
              TextButton(
                  onPressed: saving ? null : () => Navigator.pop(context),
                  child: const Text('Đóng và tải lại dữ liệu'))
          ])));
}
