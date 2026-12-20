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

class _GridShellState extends State<GridShell> {
  late final repo = widget.repository ?? MockGridRepository(widget.profile);
  late Future<List<Site>> pending = repo.load();
  int tab = 0, index = 0;
  bool dark = false, onlyOpen = true, pinnedOnly = false;
  String query = '';
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  final path = <Object>[];
  final pins = <(String, String)>{};
  bool isPinned(Asset a) => pins.contains((site.id, a.id));
  final requests = <(String, String), String>{};
  late Site site;
  bool get home => widget.profile == Profile.home;
  bool get demo => repo is MockGridRepository;
  List<Incident> get active =>
      site.events.where((e) => e.stage != Stage.closed).toList();
  List<String> get labels => home
      ? ['Nhà', 'Điện năng', 'Cảnh báo', 'Nhật ký', 'Cá nhân']
      : ['Tổng quan', 'Hệ thống', 'Sự kiện', 'Phân tích', 'Cá nhân'];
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
    final scheme = ColorScheme.fromSeed(
            seedColor: const Color(0xff278ded),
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
              if (snap.connectionState != ConnectionState.done) {
                return const Scaffold(
                    body: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError || snap.data!.isEmpty) {
                return Scaffold(
                    body: Center(
                        child: FilledButton(
                            onPressed: () =>
                                setState(() => pending = repo.load()),
                            child: Text(snap.hasError
                                ? 'Lỗi tải dữ liệu • Thử lại'
                                : 'Chưa được cấp phạm vi • Tải lại'))));
              }
              final sites = snap.data!;
              site = sites[index];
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
                                  ? (home ? 'Dream Home' : appName)
                                  : title)),
                          actions: [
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
                                    index,
                                    tab,
                                    path.lastOrNull is Incident
                                        ? 'event'
                                        : path.lastOrNull
                                  )),
                                  padding: EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      116 +
                                          MediaQuery.paddingOf(context).bottom),
                                  children: [
                                    if (path.isEmpty)
                                      StationStrip(
                                          sites,
                                          index,
                                          widget.profile.title,
                                          (i) => setState(() {
                                                index = i;
                                                reset(tab);
                                              }),
                                          sites.length > 1 && tab == 0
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
                                                ? Icons.bolt
                                                : Icons.hub_outlined,
                                            Icons.notifications_active_outlined,
                                            home
                                                ? Icons.history
                                                : Icons.insights,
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
    return switch (tab) {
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
          : reports(),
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
        if (trendsFor(site.devices(m)).isNotEmpty)
          TrendCard(trendsFor(site.devices(m))),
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
        Panel(Column(children: [
          Reading('Kết nối', a.source),
          Reading('Trạng thái', a.status),
        ])),
        if (trendsFor([a]).isNotEmpty) TrendCard(trendsFor([a])),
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
        Wrap(spacing: 8, children: [
          for (final v in [true, false])
            ChoiceChip(
                label: Text(v ? 'Đang mở' : 'Tất cả'),
                selected: onlyOpen == v,
                onSelected: (_) => setState(() => onlyOpen = v))
        ]),
        if ((onlyOpen ? active : site.events).isEmpty)
          const Text('Không có sự kiện.'),
        for (final e in onlyOpen ? active : site.events) event(e)
      ];
  List<Widget> reports() => [
        EventRing(site),
        if (trendsFor(site.assets).isNotEmpty)
          TrendCard(trendsFor(site.assets)),
        for (final r in site.reports.entries)
          Panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            heading(r.key),
            const SizedBox(height: 8),
            Text(r.value)
          ])),
        if (site.reports.isEmpty) const Text('Chưa có báo cáo.'),
        for (final m in [Module.station, Module.balance, Module.meter])
          if (site.access.containsKey(m))
            link(m.title, 'Xem dữ liệu tại trạm', m.icon, () => go(m))
      ];
  List<Widget> account() => [
        const Text('$appName  •  $appVersion'),
        heading(widget.user?.displayName ?? widget.profile.title),
        SwitchListTile(
            title: const Text('Giao diện tối'),
            value: dark,
            onChanged: (v) => setState(() => dark = v)),
        heading('Quyền tại trạm'),
        for (final m in site.access.keys)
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
            onPressed: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const RoleSelectorScreen()),
                (_) => false),
            child: Text(widget.user == null ? 'Đổi hồ sơ mẫu' : 'Đăng xuất'))
      ];
}
