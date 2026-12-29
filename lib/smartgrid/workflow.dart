import 'electrical.dart';
import 'package:material_ui/material_ui.dart';
import 'domain.dart';
import 'components.dart';
import 'stations_repository.dart';
import 'incident_history.dart';

class IncidentView extends StatefulWidget {
  final Site site;
  final Incident event;
  final GridRepository repository;
  final ValueChanged<Asset> open;
  final ValueChanged<Incident> changed;
  final bool localOnly;
  final int refreshVersion;
  const IncidentView(
      this.site, this.event, this.repository, this.open, this.changed,
      {super.key, this.localOnly = false, this.refreshVersion = 0});
  @override
  State<IncidentView> createState() => _IncidentViewState();
}

class _IncidentViewState extends State<IncidentView> {
  bool busy = false, loading = false, synchronized = false;
  String? error;
  MobileIncidentPermissions? permissions;
  int requestId = 0;
  late Incident event = widget.event;
  final note = TextEditingController();
  bool get live => !widget.localOnly && widget.repository is StationsRepository;

  @override
  void initState() {
    super.initState();
    if (live) loadDetails();
  }

  @override
  void didUpdateWidget(covariant IncidentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.event.id != oldWidget.event.id ||
        widget.repository != oldWidget.repository) {
      requestId++;
      event = widget.event;
      note.clear();
      synchronized = false;
      if (live) loadDetails();
    } else {
      if (widget.event.version > event.version) event = widget.event;
      if (live && !busy && widget.refreshVersion != oldWidget.refreshVersion) {
        loadDetails();
      }
    }
  }

  Future<void> loadDetails() async {
    if (!live || busy) return;
    final id = ++requestId;
    setState(() {
      loading = true;
      synchronized = false;
      error = null;
    });
    try {
      final repository = widget.repository as StationsRepository;
      final access = await repository.loadMobileIncidentPermissions();
      if (!mounted || id != requestId) return;
      setState(() => permissions = access);
      if (!access.canViewIncidents) {
        throw const StationApiException(403,
            code: 'DASHBOARD_PERMISSION_REQUIRED');
      }
      final next = await repository.loadMobileIncident(event.id);
      if (!mounted || id != requestId) return;
      if (next.device != event.device || next.version < event.version) {
        throw const FormatException('Dữ liệu phiếu tải lại không nhất quán.');
      }
      setState(() {
        event = next;
        synchronized = true;
      });
      widget.changed(next);
    } catch (exception) {
      if (!mounted || id != requestId) return;
      setState(() => error = 'Không tải được chi tiết phiếu: $exception');
    } finally {
      if (mounted && id == requestId) setState(() => loading = false);
    }
  }

  Future<void> advance(String action) async {
    final current = event;
    final text = note.text.trim();
    if (text.isEmpty && current.stage != Stage.open) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập thông tin xử lý.')));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final assignee = current.stage == Stage.accepted ? text : null;
      final next = widget.localOnly
          ? current.advance('$action $text'.trim(), assignee: assignee)
          : await widget.repository.advance(widget.site.id, current,
              live ? (text.isEmpty ? action : text) : '$action $text'.trim(),
              assignee: assignee);
      if (!mounted) return;
      setState(() {
        event = next;
        note.clear();
      });
      widget.changed(next);
    } on StationApiException catch (exception) {
      if (!mounted) return;
      setState(() {
        busy = false;
        synchronized = false;
        error = exception.toString();
      });
      if (exception.status == 403) {
        await loadDetails();
        if (mounted) setState(() => error = exception.toString());
      } else if (exception.status == 409) {
        await loadDetails();
        if (!mounted) return;
        setState(() => error = synchronized
            ? 'Phiếu đã được cập nhật ở nơi khác. Đã tải trạng thái mới; '
                'ghi chú của bạn được giữ lại. Hãy kiểm tra trước khi thao tác tiếp.'
            : 'Phiếu đã được cập nhật ở nơi khác. Chưa tải được trạng thái mới; '
                'hãy tải lại phiếu trước khi thao tác tiếp.');
      }
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        synchronized = false;
        error = 'Chưa xác nhận được kết quả cập nhật. '
            'Hãy tải lại phiếu trước khi thao tác tiếp. $exception';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    requestId++;
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = event;
    final a =
        widget.site.assets.where((asset) => asset.id == e.device).firstOrNull;
    final action = switch (e.stage) {
      Stage.open => 'Tiếp nhận',
      Stage.accepted => 'Giao việc',
      Stage.assigned => 'Xác minh kết quả',
      Stage.verified => 'Đóng phiếu',
      Stage.closed => ''
    };
    // Live incident permissions are enforced by the API. A linked meter need
    // not appear in the currently loaded station/device page to process a ticket.
    final canAct = live
        ? permissions?.canProcessIncident == true
        : (a != null && widget.site.allows(a, e.needed));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading(e.title),
      Text('#${e.id}', style: Theme.of(context).textTheme.bodySmall),
      line('Tạo lúc', incidentTime(e.time)),
      if (e.updatedAt != null)
        line('Cập nhật lúc', incidentTime(e.updatedAt!.toIso8601String())),
      Text(e.detail),
      if (live) ...[
        const SizedBox(height: 8),
        if (loading) const LinearProgressIndicator(),
        Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
                key: const ValueKey('incident-reload'),
                onPressed: busy || loading ? null : loadDetails,
                icon: const Icon(Icons.refresh),
                label: const Text('Tải lại phiếu'))),
        if (!loading && !synchronized)
          const Text(
              'Đang hiển thị bản ghi trước. Cần tải lại chi tiết trước khi xử lý.'),
      ],
      if (error != null)
        Panel(Text(error!, key: const ValueKey('incident-error'))),
      const SizedBox(height: 14),
      if (a == null)
        line('Điểm đo', e.device)
      else
        link(a.name, a.id, a.module.icon, () => widget.open(a)),
      heading('Nhật ký xử lý'),
      line('Trạng thái', e.stage.label),
      if (e.assignee != null) line('Đội phụ trách', e.assignee!),
      IncidentHistory(e),
      if (live && synchronized && !canAct && action.isNotEmpty)
        const Text(
            'Tài khoản chỉ có quyền xem phiếu; chưa được cấp quyền xử lý (49).'),
      if (action.isNotEmpty && canAct) ...[
        const SizedBox(height: 12),
        TextField(
            key: const ValueKey('incident-note'),
            controller: note,
            enabled: !busy,
            maxLength: e.stage == Stage.accepted ? 120 : 4000,
            decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: e.stage == Stage.accepted
                    ? 'Đội phụ trách'
                    : 'Ghi chú xử lý')),
        const SizedBox(height: 12),
        FilledButton(
            key: const ValueKey('incident-advance'),
            onPressed: busy || loading || (live && !synchronized)
                ? null
                : () => advance(action),
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(action)),
      ]
    ]);
  }
}

Future<String?> askReason(BuildContext context, Asset a, Site site) async {
  String reason = '';
  return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(a.command!),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                StatusMark(a.status),
                Text(
                    '${site.title} • ${a.id}\n${site.updated}\nChỉ tạo đề nghị mô phỏng. Không điều khiển thiết bị.'),
                TextField(
                    onChanged: (v) => reason = v.trim(),
                    decoration:
                        const InputDecoration(labelText: 'Lý do yêu cầu'))
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Hủy')),
                FilledButton(
                    onPressed: () {
                      if (reason.isNotEmpty) Navigator.pop(ctx, reason);
                    },
                    child: const Text('Tạo đề nghị'))
              ]));
}
