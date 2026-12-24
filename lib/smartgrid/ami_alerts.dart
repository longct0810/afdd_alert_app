import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'stations_repository.dart';

class AmiAlertsPage extends StatefulWidget {
  final StationsRepository repository;
  final String categoryId;
  final int refreshVersion;

  const AmiAlertsPage({
    super.key,
    required this.repository,
    required this.categoryId,
    this.refreshVersion = 0,
  });

  @override
  State<AmiAlertsPage> createState() => _AmiAlertsPageState();
}

class _AmiAlertsPageState extends State<AmiAlertsPage> {
  List<AmiOperationalAlert>? alerts;
  String? error;
  bool loading = true;
  int requestId = 0;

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
                child: Text(rows.isEmpty
                    ? 'Không có cảnh báo vận hành'
                    : 'Tổng số cảnh báo')),
            Text('${rows.length}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))
          ])),
          if (rows.isEmpty)
            const Panel(Column(children: [
              Icon(Icons.verified_outlined, size: 38, color: Colors.teal),
              SizedBox(height: 8),
              Text('Không có cảnh báo vận hành trong phạm vi danh mục.',
                  textAlign: TextAlign.center)
            ])),
          for (final (index, alert) in rows.indexed)
            _AmiOperationalAlertCard(
                alert: alert, key: ValueKey('${alert.meterId}-$index'))
        ]));
  }
}

class _AmiOperationalAlertCard extends StatelessWidget {
  final AmiOperationalAlert alert;
  const _AmiOperationalAlertCard({super.key, required this.alert});

  @override
  Widget build(BuildContext context) => Panel(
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
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium),
        const Divider(height: 24),
        _AlertTimeRow(label: 'Bắt đầu', value: alert.alertTime),
        const SizedBox(height: 6),
        _AlertTimeRow(
            label: 'Gần nhất', value: alert.latestAlertTime, latest: true)
      ]),
      tint: Colors.deepOrange.withValues(alpha: .025));
}

class _AlertTimeRow extends StatelessWidget {
  final String label;
  final String value;
  final bool latest;
  const _AlertTimeRow(
      {required this.label, required this.value, this.latest = false});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(latest ? Icons.update : Icons.schedule,
            size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 7),
        Text('$label: ', style: Theme.of(context).textTheme.bodySmall),
        Expanded(
            child: Text(value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall))
      ]);
}

List<Widget> _withSpacing(List<Widget> children) => [
      for (final (index, child) in children.indexed) ...[
        child,
        if (index < children.length - 1) const SizedBox(height: 12)
      ]
    ];
