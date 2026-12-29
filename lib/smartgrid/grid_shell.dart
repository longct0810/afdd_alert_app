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
import '../services/auth_session_store.dart';
import 'electrical.dart';
import 'art.dart';
import 'dashboard.dart';
import 'ami_dashboard.dart';
import 'ami_alerts.dart';
import 'ami_tickets.dart';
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
import '../widgets/personal_account_view.dart';

class GridShell extends StatefulWidget {
  final AuthUser? user;
  final Profile profile;
  final GridRepository? repository;
  final AuthSessionStore sessionStore;
  const GridShell(
      {super.key,
      this.user,
      this.profile = Profile.manager,
      this.repository,
      this.sessionStore = const DeviceAuthSessionStore()});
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
  bool sessionExpired = false;
  int dataRevision = 0, permissionRequestId = 0;
  MobileIncidentPermissions? incidentPermissions;
  String? incidentPermissionError;
  bool loadingIncidentPermissions = false, requestingTicket = false;

  Future<void> loadIncidentPermissions() async {
    if (repo is! StationsRepository || !ami) return;
    final requestId = ++permissionRequestId;
    setState(() {
      loadingIncidentPermissions = true;
      incidentPermissionError = null;
    });
    try {
      final permissions =
          await (repo as StationsRepository).loadMobileIncidentPermissions();
      if (!mounted || requestId != permissionRequestId) return;
      setState(() => incidentPermissions = permissions);
    } catch (error) {
      if (!mounted || requestId != permissionRequestId) return;
      setState(() {
        incidentPermissions = null;
        incidentPermissionError = error.toString();
      });
    } finally {
      if (mounted && requestId == permissionRequestId) {
        setState(() => loadingIncidentPermissions = false);
      }
    }
  }

  bool get canCreateIncident =>
      demo ||
      (!loadingIncidentPermissions &&
          incidentPermissions?.canCreateIncident == true &&
          !requestingTicket);

  Widget incidentAccessStatus() {
    if (loadingIncidentPermissions) return const LinearProgressIndicator();
    if (incidentPermissionError != null) {
      return Panel(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            'Không kiểm tra được quyền tạo/xử lý phiếu: $incidentPermissionError'),
        TextButton(
            onPressed: loadIncidentPermissions,
            child: const Text('Kiểm tra lại quyền'))
      ]));
    }
    if (incidentPermissions?.canCreateIncident == false) {
      return const Panel(Text(
          'Tài khoản chưa có quyền tạo phiếu yêu cầu xử lý. Liên hệ quản trị viên để được cấp quyền.'));
    }
    return const SizedBox.shrink();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!home && repo is StationsRepository) {
      loadProfile();
      if (ami) loadIncidentPermissions();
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
      if (ami) await loadIncidentPermissions();
      final rows = await loadSites();
      final previousSites = <String, Site>{
        for (final oldSite in loadedSites ?? <Site>[]) oldSite.id: oldSite,
        if (hasSite) site.id: site
      };
      final Map<String, List<Incident>> localTicketsBySite = {
        for (final oldSite in previousSites.values)
          oldSite.id: oldSite.events
              .where((Incident event) => event.id.startsWith('AMI-'))
              .toList()
      };
      for (final newSite in rows) {
        final newEventIds =
            newSite.events.map((Incident event) => event.id).toSet();
        final localTickets =
            localTicketsBySite[newSite.id] ?? const <Incident>[];
        newSite.events.insertAll(0,
            localTickets.where((Incident event) => newEventIds.add(event.id)));
      }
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
            if (error.status == 401) refreshTimer?.cancel();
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

  Future<void> logout() async {
    try {
      if (widget.user != null) await widget.sessionStore.clearSession();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không thể xóa phiên đăng nhập: $error')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
            builder: (_) =>
                RoleSelectorScreen(sessionStore: widget.sessionStore)),
        (_) => false);
  }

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
  late Future<List<Site>> pending = loadSites();
  int tab = 0, index = 0, incidentPage = 1;
  bool dark = false, onlyOpen = true, pinnedOnly = false;
  bool hasMoreIncidents = false, loadingMoreIncidents = false;
  String? incidentPageError;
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
  Future<List<Site>> loadSites() async {
    try {
      if (ami && repo is StationsRepository) {
        final page = await (repo as StationsRepository).loadMobileIncidents();
        incidentPage = page.page;
        hasMoreIncidents = page.hasMore;
        return [
          Site(
              widget.user?.categoryId ?? 'ami',
              widget.user?.displayName ?? 'AMI',
              '',
              {
                Module.meter: {Grant.acknowledge, Grant.assign, Grant.resolve}
              },
              [],
              page.incidents,
              {})
        ];
      }
      return await repo.load();
    } on StationApiException catch (error) {
      if (error.status == 401 && widget.user != null) {
        await widget.sessionStore.clearSession();
        sessionExpired = true;
      }
      rethrow;
    }
  }

  List<Incident> get active =>
      site.events.where((e) => e.stage != Stage.closed).toList();
  bool get ami =>
      widget.user?.accountType == MobileAccountType.ami ||
      (widget.user == null && widget.profile == Profile.ami);
  List<String> get labels => home
      ? ['Nhà', 'Thiết bị', 'Cảnh báo', 'Điện năng', 'Cá nhân']
      : ami
          ? ['Tổng quan', 'Phiếu yêu cầu', 'Điểm đo', 'Cảnh báo', 'Tài khoản']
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
      return AfddMqttScreen(
          user: widget.user!, sessionStore: widget.sessionStore);
    }
    if (home) {
      return DreamhomeScreen(repository: homeRepository, user: widget.user);
    }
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
                          onPressed: sessionExpired
                              ? logout
                              : () => setState(() {
                                    loadedSites = null;
                                    refreshError = null;
                                    pending = loadSites();
                                  }),
                          child: Text(
                              sessionExpired ? 'Đăng nhập lại' : 'Tải lại')),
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
                                            ami
                                                ? Icons.assignment_outlined
                                                : home
                                                    ? Icons.electrical_services
                                                    : Icons.hub_outlined,
                                            ami
                                                ? Icons.speed_outlined
                                                : Icons
                                                    .notifications_active_outlined,
                                            ami
                                                ? Icons.warning_amber_rounded
                                                : home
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
                  if (i < 0) {
                    site.events.insert(0, next);
                  } else {
                    site.events[i] = next;
                  }
                  for (int j = 0; j < path.length; j++) {
                    if (path[j] is Incident &&
                        (path[j] as Incident).id == item.id) {
                      path[j] = next;
                    }
                  }
                }),
            key: ValueKey('incident-${item.id}'),
            refreshVersion: dataRevision,
            localOnly: demo)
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
    if (ami) {
      return switch (tab) {
        0 => [
            if (!demo) incidentAccessStatus(),
            AmiOverview(
                site: site,
                canCreateTicket: canCreateIncident,
                repository: repo is StationsRepository
                    ? repo as StationsRepository
                    : null,
                dataRevision: dataRevision,
                tickets: site.events,
                openTicket: go,
                createTicket: (point) => createAmiTicket(point))
          ],
        1 => [if (!demo) incidentAccessStatus(), ...amiTickets()],
        2 => system(),
        3 => [if (!demo) incidentAccessStatus(), amiAlertsPage()],
        _ => account()
      };
    }

    return switch (tab) {
      0
          when repo is StationsRepository &&
              widget.user?.accountType == MobileAccountType.stationTechnician =>
        [
          GridDashboard(
              site: site,
              active: active,
              event: (e) => event(e, compact: true),
              device: device,
              isPinned: isPinned,
              go: go,
              metrics: [
                (site.assets.length.toString().padLeft(2, '0'), 'Thiết bị'),
                (
                  site.alertCount?.toString().padLeft(2, '0') ?? '—',
                  'Cảnh báo'
                ),
                (site.access.length.toString().padLeft(2, '0'), 'Phân hệ')
              ],
              information: liveOverview())
        ],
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

  List<Widget> amiTickets() {
    final tickets = onlyOpen ? active : site.events;
    return [
      Row(children: [
        Expanded(child: heading('Phiếu yêu cầu xử lý')),
        Text('${tickets.length} phiếu',
            style: Theme.of(context).textTheme.bodySmall)
      ]),
      Wrap(spacing: 8, children: [
        for (final value in [true, false])
          ChoiceChip(
              label: Text(value
                  ? 'Đang mở (${active.length})'
                  : 'Tất cả (${site.events.length})'),
              selected: onlyOpen == value,
              onSelected: (_) => setState(() => onlyOpen = value))
      ]),
      if (tickets.isEmpty)
        const Panel(Column(children: [
          Icon(Icons.assignment_turned_in_outlined, size: 36),
          SizedBox(height: 8),
          Text('Không có phiếu trong danh sách này.',
              textAlign: TextAlign.center)
        ])),
      for (final incident in tickets)
        AmiTicketCard(incident: incident, onTap: () => go(incident)),
      if (incidentPageError != null)
        Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Không tải thêm được phiếu: $incidentPageError'),
          TextButton.icon(
              onPressed: loadMoreIncidents,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'))
        ])),
      if (hasMoreIncidents)
        Center(
            child: TextButton.icon(
                onPressed: loadingMoreIncidents ? null : loadMoreIncidents,
                icon: loadingMoreIncidents
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.expand_more),
                label: const Text('Tải thêm phiếu')))
    ];
  }

  Future<void> loadMoreIncidents() async {
    if (loadingMoreIncidents ||
        !hasMoreIncidents ||
        repo is! StationsRepository) {
      return;
    }
    setState(() {
      loadingMoreIncidents = true;
      incidentPageError = null;
    });
    try {
      final page = await (repo as StationsRepository)
          .loadMobileIncidents(page: incidentPage + 1);
      if (!mounted) return;
      setState(() {
        final existingIds = site.events.map((incident) => incident.id).toSet();
        site.events.addAll(page.incidents
            .where((incident) => !existingIds.contains(incident.id)));
        incidentPage = page.page;
        hasMoreIncidents = page.hasMore;
        loadingMoreIncidents = false;
      });
    } on Exception catch (exception) {
      if (!mounted) return;
      setState(() {
        incidentPageError = exception.toString();
        loadingMoreIncidents = false;
      });
    }
  }

  Future<void> createAmiTicket(AmiMeterPoint point,
      {AmiOperationalAlert? alert}) async {
    if (requestingTicket || point.identifierType == null) return;
    setState(() => requestingTicket = true);
    try {
      if (!demo) {
        await loadIncidentPermissions();
        if (!mounted) return;
        if (loadingIncidentPermissions ||
            incidentPermissions?.canCreateIncident != true) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(incidentPermissionError ??
                  'Tài khoản chưa được cấp quyền Tạo phiếu yêu cầu xử lý (48).')));
          return;
        }
      }
      await submitAmiTicket(point, alert: alert);
    } finally {
      if (mounted) setState(() => requestingTicket = false);
    }
  }

  Future<void> submitAmiTicket(AmiMeterPoint point,
      {AmiOperationalAlert? alert}) async {
    final request = await requestAmiTicket(context, point,
        localOnly: demo, initialDescription: alert?.description);
    if (request == null || !mounted) return;
    Incident ticket;
    if (repo is StationsRepository) {
      try {
        ticket = await (repo as StationsRepository).createMobileIncident(
          meterId: point.asset.id,
          meterIdentifierType: point.identifierType,
          title: alert?.alertType ?? 'Yêu cầu xử lý mất dữ liệu',
          description: request.description,
          sourceAlertKey: alert?.sourceAlertKey,
        );
      } on Exception catch (error) {
        if (mounted) {
          if (error is StationApiException && error.status == 403) {
            await loadIncidentPermissions();
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Không tạo được phiếu: $error')));
        }
        return;
      }
    } else {
      final now = DateTime.now();
      ticket = Incident(
          'AMI-${now.millisecondsSinceEpoch}',
          point.asset.id,
          alert?.alertType ?? 'Yêu cầu xử lý mất dữ liệu',
          '${now.hour.toString().padLeft(2, '0')}:'
              '${now.minute.toString().padLeft(2, '0')}',
          request.description,
          history: ['Đã tạo phiếu']);
    }
    if (!mounted) return;
    setState(() {
      if (site.assets.every((asset) => asset.id != ticket.device)) {
        site.assets.add(Asset(
            ticket.device,
            point.asset.name,
            point.asset.module,
            point.asset.source,
            point.asset.status,
            point.asset.readings,
            point.asset.series));
      }
      site.events.removeWhere((existing) => existing.id == ticket.id);
      site.events.insert(0, ticket);
      onlyOpen = true;
      path.add(ticket);
      dataRevision++;
    });
  }

  List<Widget> liveOverview() {
    final alertCount = site.alertCount;
    final alertColor = alertCount == null
        ? Colors.orange
        : alertCount > 0
            ? Colors.red
            : Colors.teal;
    final alertText = site.reports['Cảnh báo'];
    return [
      if (alertText != null)
        Panel(
            Row(children: [
              Icon(
                  alertCount == null
                      ? Icons.help_outline
                      : alertCount > 0
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline,
                  color: alertColor),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('CẢNH BÁO TRẠM',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(alertText),
                    Text(site.updated,
                        style: Theme.of(context).textTheme.bodySmall)
                  ]))
            ]),
            tint: alertColor),
      heading('Số liệu trạm'),
      Panel(Column(children: [
        line('Cập nhật', site.updated),
        for (final entry in site.summary.entries) line(entry.key, entry.value),
        for (final entry
            in site.reports.entries.where((e) => e.key != 'Cảnh báo'))
          line(entry.key, entry.value)
      ]))
    ];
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
  Widget amiAlertsPage() {
    final categoryId = widget.user?.categoryId?.trim();
    if (repo is StationsRepository &&
        categoryId != null &&
        categoryId.isNotEmpty) {
      return AmiAlertsPage(
          repository: repo as StationsRepository,
          categoryId: categoryId,
          refreshVersion: dataRevision,
          onOpenTicket: go,
          canCreateTicket: canCreateIncident,
          onCreateTicket: (alert) => createAmiTicket(
              AmiMeterPoint(
                  asset: Asset(
                      alert.meterId,
                      alert.customerName.isEmpty
                          ? 'Điểm đo ${alert.meterId}'
                          : alert.customerName,
                      Module.meter,
                      'AMI',
                      'Có cảnh báo',
                      const {},
                      const []),
                  connected: null,
                  hasTodayData: null),
              alert: alert));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Cảnh báo vận hành'),
      if (site.events.isEmpty)
        const Panel(Text('Chưa có dữ liệu cảnh báo trong chế độ mô phỏng.'))
      else
        for (final incident in site.events) event(incident)
    ]);
  }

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
        heading(ami ? 'Phiếu yêu cầu xử lý' : 'Cảnh báo'),
        Wrap(spacing: 8, children: [
          for (final v in [true, false])
            ChoiceChip(
                label: Text(v ? 'Đang mở' : 'Tất cả'),
                selected: onlyOpen == v,
                onSelected: (_) => setState(() => onlyOpen = v))
        ]),
        if ((onlyOpen ? active : site.events).isEmpty)
          Text(ami ? 'Không có phiếu đang mở.' : 'Không có cảnh báo.'),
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
        PersonalAccountView(
          displayName: profile?['displayName'] as String? ??
              widget.user?.displayName ??
              widget.profile.title,
          accountType: widget.user?.accountType.label ?? widget.profile.title,
          username: profile?['username']?.toString(),
          avatar: repo is StationsRepository ? avatar() : null,
          sections: [
            if (profileError != null)
              PersonalAccountSection(
                title: 'Hồ sơ',
                icon: Icons.person_outline,
                children: [
                  ListTile(
                    title: Text(profileError!),
                    trailing: TextButton(
                      onPressed: loadProfile,
                      child: const Text('Tải lại'),
                    ),
                  ),
                ],
              ),
            PersonalAccountSection(
              title: 'Giao diện',
              icon: Icons.palette_outlined,
              children: [
                SwitchListTile(
                  title: const Text('Giao diện tối'),
                  value: dark,
                  onChanged: (value) => setState(() => dark = value),
                ),
              ],
            ),
            PersonalAccountSection(
              title: home ? 'Phạm vi dữ liệu của tôi' : 'Quyền tại trạm',
              icon: Icons.admin_panel_settings_outlined,
              children: [
                for (final module in (hasSite ? site.access.keys : <Module>[]))
                  ListTile(
                    leading: Icon(module.icon),
                    title: Text(module.title),
                    subtitle: Text([
                      'Xem',
                      if (site.access[module]!.contains(Grant.assign))
                        'Xử lý phiếu',
                      if (site.access[module]!.contains(Grant.request))
                        'Đề nghị',
                    ].join(' • ')),
                  ),
              ],
            ),
            PersonalAccountSection(
              title: 'Tài khoản',
              icon: Icons.manage_accounts_outlined,
              children: [
                if (widget.user != null)
                  ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: const Text('Mở giao diện AFDD cũ'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AppShellScreen(
                          user: widget.user!,
                          sessionStore: widget.sessionStore,
                        ),
                      ),
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title:
                      Text(widget.user == null ? 'Đổi hồ sơ mẫu' : 'Đăng xuất'),
                  onTap: logout,
                ),
              ],
            ),
          ],
        ),
      ];
}
