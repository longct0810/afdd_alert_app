import '../dreamhome/screen.dart';
import '../dreamhome/repository.dart';
import '../afdd_mqtt/afdd_mqtt_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'dreamhome_pages.dart';
import 'stations_repository.dart';
import 'device_telemetry.dart';
import 'scada_charts.dart';
import 'metric_history_charts.dart';
import 'charts.dart';
import '../brand.dart';
import 'glass.dart';
import 'electrical.dart';
import 'art.dart';
import 'dashboard.dart';
import 'package:material_ui/material_ui.dart';
import '../services/auth_repository.dart';
import '../screens/role_selector_screen.dart';
import '../screens/app_shell_screen.dart';
import 'components.dart';
import 'domain.dart';
import 'mock_repository.dart';
import 'modules.dart';
import 'workflow.dart';
import 'area_view.dart';

class GridShell extends StatefulWidget {
  final AuthUser? user;
  final Profile profile;
  final GridRepository? repository;
  const GridShell(
      {super.key, this.user, this.profile = Profile.manager, this.repository});
  @override
  State<GridShell> createState() => _GridShellState();
}

class _GridShellState extends State<GridShell> with WidgetsBindingObserver {
  Timer? refreshTimer;
  Map<String, dynamic>? profile;
  String? profileError;
  bool refreshing = false;
  List<Site>? loadedSites;
  String? refreshError;
  int dataRevision = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!home && repo is StationsRepository) {
      loadProfile();
      refreshTimer =
          Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    }
  }

  Future<void> loadProfile() async {
    try {
      final result = await (repo as StationsRepository).loadProfile();
      if (mounted) {
        setState(() {
          profile = result;
          profileError = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => profileError = error.toString());
      }
    }
  }

  Future<void> refresh() async {
    if (refreshing ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed)) {
      return;
    }
    setState(() {
      refreshing = true;
    });
    try {
      final rows = await repo.load();
      if (mounted) {
        setState(() {
          loadedSites = rows;
          refreshError = null;
          dataRevision++;
          final selected =
              hasSite ? rows.indexWhere((s) => s.id == site.id) : -1;
          index = selected < 0 ? 0 : selected;
          if (selected < 0) {
            path.clear();
          } else {
            for (var i = 0; i < path.length; i++) {
              final item = path[i];
              if (item is Asset) {
                final updated = rows[index]
                    .assets
                    .where((a) => a.id == item.id)
                    .firstOrNull;
                if (updated == null) {
                  path.clear();
                  break;
                }
                path[i] = updated;
              }
            }
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          refreshError = error.toString();
          if (error is StationApiException &&
              [401, 403].contains(error.status)) {
            loadedSites = [];
            path.clear();
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          refreshing = false;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!home &&
        state == AppLifecycleState.resumed &&
        repo is StationsRepository) {
      refresh();
    }
  }

  void logout() => Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const RoleSelectorScreen()),
      (_) => false);

  Widget avatar() {
    final url = profile?['avatarUrl'];
    ImageProvider? image;
    if (url is String && url.startsWith('data:image/')) {
      try {
        image = MemoryImage(base64Decode(url.split(',').last));
      } catch (_) {}
    } else if (url is String && !url.endsWith('.svg')) {
      image = NetworkImage(
          Uri.parse(SmartGridAuthRepository.baseUrl).resolve(url).toString());
    }
    return CircleAvatar(
        child: image == null
            ? const Icon(Icons.person_outline)
            : ClipOval(
                child: Image(
                    image: image,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.person_outline))));
  }

  late final repo = widget.repository ?? MockGridRepository(widget.profile);
  late final HomeRepository homeRepository = repo is MockGridRepository
      ? DemoHomeRepository()
      : ApiHomeRepository(widget.user ?? (repo as StationsRepository).user,
          baseUrl: repo is StationsRepository
              ? (repo as StationsRepository).baseUrl
              : SmartGridAuthRepository.baseUrl,
          client: repo is StationsRepository
              ? (repo as StationsRepository).client
              : null);
  late Future<List<Site>> pending = repo.load();
  int tab = 0, index = 0;
  bool dark = false, onlyOpen = true, pinnedOnly = false;
  String query = '';
  final search = TextEditingController();
  @override
  void dispose() {
    refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    search.dispose();
    super.dispose();
  }

  final path = <Object>[];
  final pins = <(String, String)>{};
  bool isPinned(Asset a) => pins.contains((site.id, a.id));
  final requests = <(String, String), String>{};
  late Site site;
  bool hasSite = false;
  bool get home => widget.user != null
      ? widget.user!.accountType == MobileAccountType.dreamHome
      : widget.profile == Profile.home;
  bool get demo => repo is MockGridRepository;
  List<Incident> get active =>
      site.events.where((e) => e.stage != Stage.closed).toList();
  List<String> get labels => home
      ? ['Nhà', 'Thiết bị', 'Cảnh báo', 'Điện năng', 'Cá nhân']
      : ['Tổng quan', 'Hệ thống', 'Cảnh báo', 'Biểu đồ', 'Cá nhân'];
  void go(Object item) => setState(() => path.add(item));
  void reset(int t) {
    tab = t;
    path.clear();
    query = '';
    search.clear();
    pinnedOnly = false;
    onlyOpen = true;
  }

  void select(int t) => setState(() => reset(t));
  Future<void> area(BuildContext context, List<Site> sites) async {
    final theme = Theme.of(context);
    final choice = await Navigator.push<(int, Object?)>(
        context,
        MaterialPageRoute(
            builder: (_) => Theme(data: theme, child: AreaView(sites))));
    if (choice == null || !mounted) return;
    setState(() {
      reset(0);
      index = choice.$1;
      if (choice.$2 != null) path.add(choice.$2!);
    });
  }

  String get title => switch (path.lastOrNull) {
        Module m => m.title,
        Asset a => a.id,
        Incident e => e.id,
        _ => labels[tab]
      };
  @override
  Widget build(BuildContext context) {
    if (widget.user?.accountType == MobileAccountType.dreamHome) {
      return AfddMqttScreen(user: widget.user!);
    }
    if (home)
      return DreamhomeScreen(repository: homeRepository, user: widget.user);
    final scheme = ColorScheme.fromSeed(
            seedColor: home ? const Color(0xff126b64) : const Color(0xff278ded),
            brightness: dark ? Brightness.dark : Brightness.light)
        .copyWith(
            surface: dark ? const Color(0xff091424) : const Color(0xffeff5ff),
            surfaceContainer: dark ? const Color(0xff162942) : Colors.white);
    return Theme(
        data: ThemeData(
            useMaterial3: true,
            colorScheme: scheme,
            appBarTheme: AppBarTheme(
                centerTitle: false,
                backgroundColor: Colors.transparent,
                scrolledUnderElevation: 0,
                titleTextStyle: TextStyle(
                    fontFamily: "Roboto",
                    color: scheme.onSurface,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            navigationBarTheme: NavigationBarThemeData(
                height: 68,
                backgroundColor: Colors.transparent,
                elevation: 0,
                indicatorColor:
                    dark ? scheme.primaryContainer : const Color(0xffcfe6ff),
                labelTextStyle: WidgetStatePropertyAll(TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface)))),
        child: FutureBuilder<List<Site>>(
            future: pending,
            builder: (context, snap) {
              final currentSites = loadedSites ?? snap.data;
              if (currentSites == null &&
                  snap.connectionState != ConnectionState.done) {
                return const Scaffold(
                    body: Center(child: CircularProgressIndicator()));
              }
              if (currentSites == null || currentSites.isEmpty) {
                return Scaffold(
                    appBar:
                        AppBar(title: Text(home ? 'Dreamhome' : 'SmartGrid')),
                    body:
                        ListView(padding: const EdgeInsets.all(24), children: [
                      ...account(),
                      const SizedBox(height: 24),
                      Text(refreshError ??
                          (snap.hasError
                              ? '${snap.error}'
                              : 'Chưa có trạm trong phạm vi được cấp quyền.')),
                      FilledButton(
                          onPressed: () => setState(() {
                                loadedSites = null;
                                refreshError = null;
                                pending = repo.load();
                              }),
                          child: const Text('Tải lại')),
                    ]));
              }
              final sites = currentSites;
              index = index.clamp(0, sites.length - 1);
              site = sites[index];
              hasSite = true;
              return PopScope(
                  canPop: path.isEmpty,
                  onPopInvokedWithResult: (ok, _) {
                    if (!ok && path.isNotEmpty) setState(path.removeLast);
                  },
                  child: Sky(Scaffold(
                      backgroundColor: Colors.transparent,
                      extendBody: path.isEmpty && (tab == 0 || tab == 3),
                      appBar: AppBar(
                          automaticallyImplyLeading: false,
                          leading: path.isEmpty
                              ? const AmissLogo()
                              : IconButton(
                                  onPressed: () => setState(path.removeLast),
                                  icon: const Icon(Icons.arrow_back)),
                          title: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(path.isEmpty && tab == 0
                                  ? (home ? 'Dreamhome' : appName)
                                  : title)),
                          actions: [
                            if (!demo)
                              IconButton(
                                  tooltip: 'Làm mới',
                                  onPressed: refreshing ? null : refresh,
                                  icon: refreshing
                                      ? const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2))
                                      : const Icon(Icons.refresh)),
                            if (demo)
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 5, horizontal: 10),
                                  decoration: BoxDecoration(
                                      color: scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(18)),
                                  child: Text('Mô phỏng',
                                      style: TextStyle(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12))),
                            IconButton(
                                tooltip: 'Thông báo',
                                onPressed: () => select(2),
                                icon: Badge.count(
                                    isLabelVisible: active.isNotEmpty,
                                    count: active.length,
                                    child:
                                        const Icon(Icons.notifications_none)))
                          ]),
                      body: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: ListView(
                                  key: ValueKey((
                                    site.id,
                                    tab,
                                    switch (path.lastOrNull) {
                                      Asset a => ('asset', a.id),
                                      Incident _ => 'event',
                                      final item => item,
                                    }
                                  )),
                                  padding: EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      116 +
                                          MediaQuery.paddingOf(context).bottom),
                                  children: [
                                    SizedBox(
                                        child: refreshError == null
                                            ? null
                                            : Text(
                                                'Chưa cập nhật được dữ liệu. Đang hiển thị bản ghi trước. $refreshError',
                                                style: TextStyle(
                                                    color: scheme.error))),
                                    if (path.isEmpty)
                                      StationStrip(
                                          sites,
                                          index,
                                          home
                                              ? 'Điểm cấp điện của tôi'
                                              : widget.profile.title,
                                          (i) => setState(() {
                                                index = i;
                                                reset(tab);
                                              }),
                                          sites.length > 1 && tab == 0 && !home
                                              ? () => area(context, sites)
                                              : null)
                                    else
                                      Row(children: [
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text(site.title,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold)),
                                              Text(site.updated,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall)
                                            ])),
                                        if (path.last is Module)
                                          GridArt(path.last as Module)
                                        else if (path.last is Asset)
                                          GridArt((path.last as Asset).module)
                                      ]),
                                    const SizedBox(height: 12),
                                    for (final w in page())
                                      Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: w)
                                  ]))),
                      bottomNavigationBar: SafeArea(
                          top: false,
                          minimum: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                          child: Glass(
                              blur: true,
                              radius: 32,
                              NavigationBar(
                                  selectedIndex: tab,
                                  onDestinationSelected: select,
                                  labelBehavior:
                                      MediaQuery.sizeOf(context).width >= 360 &&
                                              MediaQuery.textScalerOf(context)
                                                      .scale(1) <=
                                                  1
                                          ? NavigationDestinationLabelBehavior
                                              .alwaysShow
                                          : NavigationDestinationLabelBehavior
                                              .onlyShowSelected,
                                  destinations: [
                                    for (final (i, l) in labels.indexed)
                                      NavigationDestination(
                                          icon: Icon([
                                            Icons.dashboard_outlined,
                                            home
                                                ? Icons.electrical_services
                                                : Icons.hub_outlined,
                                            Icons.notifications_active_outlined,
                                            home
                                                ? Icons.bar_chart
                                                : Icons.show_chart,
                                            Icons.person_outline
                                          ][i]),
                                          label: l)
                                  ]))))));
            }));
  }

  List<Widget> page() {
    final item = path.lastOrNull;
    if (item is Incident) {
      return [
        IncidentView(
            site,
            item,
            repo,
            go,
            (next) => setState(() {
                  final i = site.events.indexWhere((e) => e.id == item.id);
                  site.events[i] = next;
                  for (int j = 0; j < path.length; j++) {
                    if (path[j] is Incident &&
                        (path[j] as Incident).id == item.id) {
                      path[j] = next;
                    }
                  }
                }))
      ];
    }
    if (item is Asset) return detail(item);
    if (item is Module) return module(item);
    if (home) {
      final pages = DreamhomePages(
          site: site,
          name: profile?['displayName'] as String? ??
              widget.user?.displayName ??
              'bạn',
          device: device,
          select: select);
      return switch (tab) {
        0 => pages.overview(),
        1 => [heading('Thiết bị của tôi'), ...pages.devices()],
        2 => [...pages.alerts(), ...events()],
        3 => [
            heading('Điện năng'),
            const Text('Chọn thiết bị để xem số đo điện và biểu đồ hiện có.'),
            chartsPage()
          ],
        _ => account(),
      };
    }
    return switch (tab) {
      0 when repo is StationsRepository => [
          heading('Tổng quan trạm'),
          Panel(Column(children: [
            for (final r in site.summary.entries) Reading(r.key, r.value),
          ])),
          for (final r in site.reports.entries) line(r.key, r.value),
          heading('Thiết bị'),
          for (final a in site.assets) device(a),
        ],
      0 => home
          ? module(Module.safety)
          : site.access.length == 1
              ? module(site.access.keys.first)
              : [
                  GridDashboard(
                      site: site,
                      active: active,
                      event: (e) => event(e, compact: true),
                      device: device,
                      isPinned: isPinned,
                      go: go)
                ],
      1 => home ? module(Module.meter) : system(),
      2 => events(),
      3 => home
          ? [
              heading('Nhật ký an toàn'),
              for (final e in site.events) event(e),
              if (site.events.isEmpty) const Text('Chưa có sự kiện.')
            ]
          : [chartsPage()],
      _ => account()
    };
  }

  Widget event(Incident e, {bool compact = false}) => link(
      e.title,
      compact
          ? '${e.time} • ${e.stage.label}'
          : '${e.device} • ${e.time}\n${e.stage.label}',
      e.stage == Stage.closed
          ? Icons.check_circle_outline
          : Icons.warning_amber_rounded,
      () => go(e),
      tint: e.stage == Stage.closed
          ? Colors.teal
          : e.urgent
              ? Colors.redAccent
              : Colors.orange);
  Widget device(Asset a) => Panel(
      Row(children: [
        Icon(isPinned(a) ? Icons.star : a.module.icon, color: a.module.accent),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(a.id),
          const SizedBox(height: 4),
          StatusMark(a.status)
        ])),
        const Icon(Icons.chevron_right)
      ]),
      tap: () => go(a));
  List<Widget> system() {
    final result = site.assets.where((a) =>
        (!pinnedOnly || isPinned(a)) &&
        '${a.id} ${a.name} ${a.module.title}'.toLowerCase().contains(query));
    return [
      TextField(
          controller: search,
          onChanged: (s) => setState(() => query = s.trim().toLowerCase()),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Tìm tên, mã thiết bị, phân hệ',
              border: OutlineInputBorder())),
      Wrap(spacing: 8, children: [
        FilterChip(
            label: const Text('Đã ghim'),
            selected: pinnedOnly,
            onSelected: (v) => setState(() => pinnedOnly = v)),
        if (site.access.containsKey(Module.aerial))
          ActionChip(
              label: const Text('Sơ đồ tuyến'),
              onPressed: () => go(Module.aerial))
      ]),
      if (result.isEmpty) const Text('Không tìm thấy thiết bị.'),
      for (final m in site.access.keys)
        if (result.any((a) => a.module == m))
          Panel(ExpansionTile(
              initiallyExpanded: query.isNotEmpty || pinnedOnly,
              key: ValueKey((m, query, pinnedOnly)),
              tilePadding: EdgeInsets.zero,
              title: Text(m.title),
              leading: Icon(m.icon),
              children: [
                TextButton(
                    onPressed: () => go(m), child: const Text('Mở phân hệ')),
                for (final a in result.where((a) => a.module == m)) device(a)
              ]))
    ];
  }

  List<Widget> module(Module m) => [
        if (path.isEmpty)
          Row(children: [
            Expanded(
                child:
                    heading(home && m == Module.meter ? 'Điện năng' : m.title)),
            GridArt(m)
          ]),
        for (final e in active.where((e) => site.asset(e.device).module == m))
          event(e),
        ModuleOverview(m, site, go),
        heading('Thiết bị'),
        for (final a in site.devices(m)) device(a),
        if (!home)
          Wrap(spacing: 8, children: [
            for (final other in site.access.keys.where((other) => other != m))
              ActionChip(
                  label: Text(other.title),
                  onPressed: () => setState(() {
                        if (path.isNotEmpty) path.removeLast();
                        path.add(other);
                      }))
          ])
      ];
  List<Widget> detail(Asset a) => [
        heading(a.name),
        if (repo is StationsRepository)
          DeviceTelemetry(
              key: ValueKey((site.id, a.id)),
              repository: repo as StationsRepository,
              stationCode: site.id,
              deviceId: a.id,
              deviceType: a.source,
              rmuId: a.source.toUpperCase() == 'MBA'
                  ? site.assets
                      .where((item) => item.source.toUpperCase() == 'RMU')
                      .singleOrNull
                      ?.id
                  : null,
              refreshVersion: dataRevision),
        Panel(Column(children: [
          Reading('Kết nối', a.source),
          Reading('Trạng thái', a.status),
        ])),
        if (a.readings.isNotEmpty) Panel(ElectricalReadings(a.readings)),
        OutlinedButton.icon(
            onPressed: () => setState(() {
                  if (!pins.add((site.id, a.id))) pins.remove((site.id, a.id));
                }),
            icon: Icon(isPinned(a) ? Icons.star : Icons.star_outline),
            label: Text(isPinned(a) ? 'Bỏ ghim' : 'Ghim thiết bị')),
        if (demo && a.command != null && site.allows(a, Grant.request))
          if (requests.containsKey((site.id, a.id)))
            Panel(Text(requests[(site.id, a.id)]!))
          else
            FilledButton(onPressed: () => request(a), child: Text(a.command!)),
        heading('Lịch sử sự kiện'),
        if (!site.events.any((e) => e.device == a.id))
          const Text('Không có sự kiện.'),
        for (final e in site.events.where((e) => e.device == a.id)) event(e)
      ];
  Future<void> request(Asset a) async {
    final current = site;
    final reason = await askReason(context, a, current);
    if (reason == null || !mounted) return;
    final response = await repo.command(current.id, a, reason);
    if (mounted) {
      setState(() =>
          requests[(current.id, a.id)] = '${a.command}\n$reason\n$response');
    }
  }

  List<Widget> events() => [
        heading('Cảnh báo'),
        Wrap(spacing: 8, children: [
          for (final v in [true, false])
            ChoiceChip(
                label: Text(v ? 'Đang mở' : 'Tất cả'),
                selected: onlyOpen == v,
                onSelected: (_) => setState(() => onlyOpen = v))
        ]),
        if ((onlyOpen ? active : site.events).isEmpty)
          const Text('Không có cảnh báo.'),
        for (final e in onlyOpen ? active : site.events) event(e)
      ];
  Widget chartsPage() => repo is StationsRepository
      ? widget.user?.accountType == MobileAccountType.stationTechnician
          ? MeterHistoryChartsPage(
              key: ValueKey(site.id),
              site: site,
              repository: repo as StationsRepository)
          : DeviceChartsPage(
              key: ValueKey(site.id),
              site: site,
              refreshVersion: dataRevision,
              repository: repo as StationsRepository)
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading('Biểu đồ'),
          for (final asset in site.assets)
            if (trendsFor([asset]).isNotEmpty) ...[
              heading(asset.name),
              TrendCard(trendsFor([asset])),
            ],
          if (trendsFor(site.assets).isEmpty)
            const Text('Chưa có dữ liệu biểu đồ.'),
        ]);
  List<Widget> account() => [
        const Text('$appName  •  $appVersion'),
        if (repo is StationsRepository) avatar(),
        heading(profile?['displayName'] as String? ??
            widget.user?.displayName ??
            widget.profile.title),
        if (profile?['username'] != null) Text(profile!['username'].toString()),
        if (profileError != null) ...[
          Text(profileError!),
          TextButton(
              onPressed: loadProfile, child: const Text('Tải lại hồ sơ')),
        ],
        SwitchListTile(
            title: const Text('Giao diện tối'),
            value: dark,
            onChanged: (v) => setState(() => dark = v)),
        heading(home ? 'Phạm vi dữ liệu của tôi' : 'Quyền tại trạm'),
        for (final m in (hasSite ? site.access.keys : <Module>[]))
          line(
              m.title,
              [
                'Xem',
                if (site.access[m]!.contains(Grant.assign)) 'Xử lý phiếu',
                if (site.access[m]!.contains(Grant.request)) 'Đề nghị'
              ].join(' • ')),
        if (widget.user != null)
          OutlinedButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AppShellScreen(user: widget.user!))),
              child: const Text('Mở giao diện AFDD cũ')),
        OutlinedButton(
            onPressed: logout,
            child: Text(widget.user == null ? 'Đổi hồ sơ mẫu' : 'Đăng xuất'))
      ];
}
