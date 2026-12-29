import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'domain.dart';
import 'stations_repository.dart';
import 'incident_history.dart';

class AmiAlertsPage extends StatefulWidget {
  final StationsRepository repository;
  final String categoryId;
  final int refreshVersion;
  final bool canCreateTicket;
  final Future<void> Function(AmiOperationalAlert alert)? onCreateTicket;
  final ValueChanged<Incident>? onOpenTicket;

  const AmiAlertsPage({
    super.key,
    required this.repository,
    required this.categoryId,
    this.refreshVersion = 0,
    this.canCreateTicket = false,
    this.onCreateTicket,
    this.onOpenTicket,
  });

  @override
  State<AmiAlertsPage> createState() => _AmiAlertsPageState();
}

class _AmiAlertsPageState extends State<AmiAlertsPage> {
  List<AmiOperationalAlert>? alerts;
  String? error;
  bool loading = true;
  int requestId = 0;
  String searchText = '';
  String selectedType = 'Tất cả';
  String selectedStatus = 'Tất cả';
  DateTimeRange? dateRange;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant AmiAlertsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshVersion != oldWidget.refreshVersion ||
        widget.categoryId != oldWidget.categoryId ||
        widget.repository != oldWidget.repository) {
      load();
    }
  }

  Future<void> load() async {
    final id = ++requestId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.repository
          .loadAmiOperationalAlerts(categoryId: widget.categoryId);
      if (!mounted || id != requestId) return;
      setState(() {
        alerts = result;
        loading = false;
      });
    } on Exception catch (exception) {
      if (!mounted || id != requestId) return;
      setState(() {
        error = exception.toString();
        loading = false;
      });
    }
  }

  List<AmiOperationalAlert> get visibleAlerts {
    final rows = alerts ?? const <AmiOperationalAlert>[];
    final query = searchText.trim().toLowerCase();
    return rows.where((alert) {
      final textMatch = query.isEmpty ||
          [
            alert.meterId,
            alert.customerName,
            alert.alertType,
            alert.description
          ].any((value) => value.toLowerCase().contains(query));
      final typeMatch =
          selectedType == 'Tất cả' || alert.alertType == selectedType;
      final incident = alert.incident;
      final statusMatch = switch (selectedStatus) {
        'Chưa lập phiếu' => incident == null,
        'Đang xử lý' => incident != null && incident.stage != Stage.closed,
        'Đã đóng' => incident?.stage == Stage.closed,
        _ => true,
      };
      final dateMatch = _isWithinDateRange(alert.alertTime);
      return textMatch && typeMatch && statusMatch && dateMatch;
    }).toList();
  }

  bool _isWithinDateRange(String value) {
    final range = dateRange;
    if (range == null) return true;
    final local = RegExp(r'^(\d{2})/(\d{2})/(\d{4})(?:[ T](\d{2}):(\d{2}))?$')
        .firstMatch(value.trim());
    final date = local == null
        ? DateTime.tryParse(value)?.toLocal()
        : DateTime(
            int.parse(local.group(3)!),
            int.parse(local.group(2)!),
            int.parse(local.group(1)!),
            int.tryParse(local.group(4) ?? '') ?? 0,
            int.tryParse(local.group(5) ?? '') ?? 0);
    if (date == null) return false;
    final start =
        DateTime(range.start.year, range.start.month, range.start.day);
    final endExclusive =
        DateTime(range.end.year, range.end.month, range.end.day + 1);
    return !date.isBefore(start) && date.isBefore(endExclusive);
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1),
      initialDateRange: dateRange,
    );
    if (selected != null && mounted) {
      setState(() => dateRange = selected);
    }
  }

  String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final currentAlerts = alerts;
    if (loading && currentAlerts == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('Cảnh báo vận hành'),
        const Center(
            child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator()))
      ]);
    }
    if (currentAlerts == null && error != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('Cảnh báo vận hành'),
        Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Không tải được danh sách cảnh báo: $error'),
          const SizedBox(height: 8),
          FilledButton.icon(
              onPressed: load,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'))
        ]))
      ]);
    }
    final rows = currentAlerts ?? const <AmiOperationalAlert>[];
    final types = rows.map((alert) => alert.alertType).toSet().toList()..sort();
    final shown = visibleAlerts;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withSpacing([
          Row(children: [
            Expanded(child: heading('Cảnh báo vận hành')),
            IconButton(
                tooltip: 'Làm mới cảnh báo',
                onPressed: loading ? null : load,
                icon: const Icon(Icons.refresh))
          ]),
          if (loading)
            const LinearProgressIndicator(minHeight: 2)
          else if (error != null)
            Panel(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                  'Chưa tải được dữ liệu mới. Đang hiển thị danh sách trước đó.'),
              Text(error!, style: Theme.of(context).textTheme.bodySmall),
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                      onPressed: load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại')))
            ])),
          Panel(Row(children: [
            const Icon(Icons.notifications_active_outlined,
                color: Colors.deepOrange),
            const SizedBox(width: 10),
            Expanded(
                child: Text('Đang hiển thị ${shown.length}/${rows.length}')),
            Text('${rows.length}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))
          ])),
          TextField(
              key: const ValueKey('ami-alert-search'),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm điểm đo, khách hàng hoặc nội dung',
                  border: OutlineInputBorder()),
              onChanged: (value) => setState(() => searchText = value)),
          DropdownButtonFormField<String>(
              initialValue: selectedType,
              decoration: const InputDecoration(
                  labelText: 'Loại cảnh báo',
                  border: OutlineInputBorder(),
                  isDense: true),
              items: [
                'Tất cả',
                ...types.where((type) => type != '—'),
              ]
                  .map((type) =>
                      DropdownMenuItem(value: type, child: Text(type)))
                  .toList(),
              onChanged: (value) =>
                  setState(() => selectedType = value ?? 'Tất cả')),
          Row(children: [
            OutlinedButton.icon(
                onPressed: _selectDateRange,
                icon: const Icon(Icons.date_range),
                label: Text(dateRange == null
                    ? 'Khoảng thời gian'
                    : '${_dateLabel(dateRange!.start)} – ${_dateLabel(dateRange!.end)}')),
            if (dateRange != null)
              IconButton(
                  tooltip: 'Xóa khoảng thời gian',
                  onPressed: () => setState(() => dateRange = null),
                  icon: const Icon(Icons.clear))
          ]),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final status in [
              'Tất cả',
              'Chưa lập phiếu',
              'Đang xử lý',
              'Đã đóng'
            ])
              ChoiceChip(
                  label: Text(status),
                  selected: selectedStatus == status,
                  onSelected: (_) => setState(() => selectedStatus = status))
          ]),
          if (rows.isEmpty)
            const Panel(Column(children: [
              Icon(Icons.verified_outlined, size: 38, color: Colors.teal),
              SizedBox(height: 8),
              Text('Không có cảnh báo vận hành trong phạm vi danh mục.',
                  textAlign: TextAlign.center)
            ]))
          else if (shown.isEmpty)
            const Panel(Text('Không tìm thấy cảnh báo phù hợp với bộ lọc.'))
          else
            for (final alert in shown)
              _AmiOperationalAlertCard(
                  alert: alert, onTap: () => _showDetails(alert))
        ]));
  }

  Future<void> _showDetails(AmiOperationalAlert alert) async {
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      Text(alert.alertType,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      _AlertTimeRow(label: 'Điểm đo', value: alert.meterId),
                      _AlertTimeRow(
                          label: 'Khách hàng', value: alert.customerName),
                      _AlertTimeRow(label: 'Bắt đầu', value: alert.alertTime),
                      _AlertTimeRow(
                          label: 'Gần nhất', value: alert.latestAlertTime),
                      const Divider(height: 24),
                      Text(alert.description),
                      if (alert.incident != null) ...[
                        const Divider(height: 24),
                        Text('Phiếu xử lý: ${alert.incident!.stage.label}'),
                        if (alert.incident!.assignee != null)
                          Text('Đội phụ trách: ${alert.incident!.assignee}'),
                        IncidentHistory(alert.incident!),
                        if (widget.onOpenTicket != null)
                          FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                widget.onOpenTicket!(alert.incident!);
                              },
                              icon: const Icon(Icons.assignment_outlined),
                              label: const Text('Mở phiếu xử lý'))
                      ] else if (widget.onCreateTicket != null &&
                          widget.canCreateTicket) ...[
                        const SizedBox(height: 16),
                        FilledButton.icon(
                            onPressed: () async {
                              Navigator.pop(context);
                              await widget.onCreateTicket!(alert);
                              if (mounted) await load();
                            },
                            icon: const Icon(Icons.assignment_add),
                            label: const Text('Tạo phiếu xử lý'))
                      ]
                    ])))));
  }
}

class _AmiOperationalAlertCard extends StatelessWidget {
  final AmiOperationalAlert alert;
  final VoidCallback onTap;
  const _AmiOperationalAlertCard({required this.alert, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final incident = alert.incident;
    final stageColor = incident == null
        ? Colors.deepOrange
        : incident.stage == Stage.closed
            ? Colors.teal
            : Colors.blue;
    final status = incident?.stage.label ?? 'Chưa lập phiếu';
    return Panel(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: Colors.deepOrange.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.warning_amber_rounded,
                    color: Colors.deepOrange)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(alert.alertType,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Điểm đo ${alert.meterId} • ${alert.customerName}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall)
                ])),
            const SizedBox(width: 8),
            Text('#${alert.sequence}',
                style: Theme.of(context).textTheme.bodySmall)
          ]),
          const SizedBox(height: 12),
          Text(alert.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium),
          const Divider(height: 24),
          _AlertTimeRow(label: 'Bắt đầu', value: alert.alertTime),
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.assignment_outlined, size: 16, color: stageColor),
            const SizedBox(width: 7),
            Text('Theo dõi: ', style: Theme.of(context).textTheme.bodySmall),
            Expanded(
                child: Text(status,
                    textAlign: TextAlign.end,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: stageColor)))
          ]),
          Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Chi tiết')))
        ]),
        tint: Colors.deepOrange.withValues(alpha: .025));
  }
}

class _AlertTimeRow extends StatelessWidget {
  final String label;
  final String value;
  const _AlertTimeRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Icon(Icons.schedule,
            size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 7),
        Text('$label: ', style: Theme.of(context).textTheme.bodySmall),
        Expanded(
            child: Text(value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall))
      ]));
}

List<Widget> _withSpacing(List<Widget> children) => [
      for (final (index, child) in children.indexed) ...[
        child,
        if (index < children.length - 1) const SizedBox(height: 12)
      ]
    ];
