import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'device_telemetry.dart';
import 'domain.dart';
import 'electrical.dart';
import 'scada_view.dart';
import 'stations_repository.dart';

class DeviceChartsPage extends StatefulWidget {
  final Site site;
  final int refreshVersion;
  final StationsRepository repository;
  const DeviceChartsPage(
      {super.key,
      required this.site,
      required this.repository,
      this.refreshVersion = 0});
  @override
  State<DeviceChartsPage> createState() => _DeviceChartsPageState();
}

class _DeviceChartsPageState extends State<DeviceChartsPage> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final assets = widget.site.assets;
    if (assets.isEmpty) return const Text('Chưa có thiết bị để xem biểu đồ.');
    final asset =
        assets.where((a) => a.id == selected).firstOrNull ?? assets.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Biểu đồ'),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
          key: ValueKey(asset.id),
          initialValue: asset.id,
          isExpanded: true,
          decoration: const InputDecoration(
              labelText: 'Thiết bị', border: OutlineInputBorder()),
          items: [
            for (final a in assets)
              DropdownMenuItem(
                  value: a.id,
                  child: Text('${a.name} • ${a.id}',
                      overflow: TextOverflow.ellipsis))
          ],
          onChanged: (value) => setState(() {
                selected = value;
              })),
      const SizedBox(height: 12),
      DeviceTelemetry(
          key: ValueKey((widget.site.id, asset.id)),
          repository: widget.repository,
          stationCode: widget.site.id,
          deviceId: asset.id,
          deviceType: asset.source,
          chartsOnly: true,
          refreshVersion: widget.refreshVersion),
    ]);
  }
}

/// Compare actual snapshot readings; no invented time samples.
class ScadaCharts extends StatelessWidget {
  final List<DeviceReading> readings;
  final String deviceType;
  const ScadaCharts(
      {super.key, required this.readings, required this.deviceType});
  @override
  Widget build(BuildContext context) {
    final values = {for (final r in readings) int.tryParse(r.ioa): r};
    final groups = scadaSections(deviceType, readings).where((s) =>
        s.rows.length == 3 &&
        s.rows.every((r) => ['A', 'B', 'C'].contains(r.first.label)) &&
        s.rows.expand((r) => r).any((p) => values.containsKey(p.ioa)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text(
          'So sánh pha theo bản ghi gần nhất. Chưa có chuỗi dữ liệu theo thời gian.'),
      if (groups.isEmpty)
        const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Chưa có thông số phù hợp để vẽ biểu đồ.')),
      for (final group in groups)
        for (var column = 0; column < group.rows.first.length; column++)
          Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Panel(
                  _PhaseBars(group: group, column: column, values: values))),
    ]);
  }
}

class _PhaseBars extends StatelessWidget {
  final ScadaSection group;
  final int column;
  final Map<int?, DeviceReading> values;
  const _PhaseBars(
      {required this.group, required this.column, required this.values});
  @override
  Widget build(BuildContext context) {
    final numbers = [
      for (final row in group.rows)
        num.tryParse(values[row[column].ioa]?.value ?? '')
    ];
    final finite = numbers.whereType<num>().where((v) => v.isFinite).toList();
    final max = finite.fold<num>(0, (a, b) => a > b.abs() ? a : b.abs());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('${group.title} • ${group.columns[column + 1]}'),
      for (final (i, row) in group.rows.indexed) ...[
        const SizedBox(height: 12),
        Row(children: [
          Text(row[column].label,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: phaseColors[row[column].label])),
          const SizedBox(width: 10),
          Expanded(
              child: LinearProgressIndicator(
                  minHeight: 12,
                  borderRadius: BorderRadius.circular(6),
                  color: phaseColors[row[column].label],
                  value: numbers[i] == null || !numbers[i]!.isFinite || max == 0
                      ? 0
                      : numbers[i]!.abs() / max)),
          const SizedBox(width: 10),
          Text(scadaValue(row[column], values[row[column].ioa])),
        ]),
        if (values[row[column].ioa]?.time.isNotEmpty ?? false)
          Text(values[row[column].ioa]!.time,
              style: Theme.of(context).textTheme.bodySmall),
      ],
      const SizedBox(height: 8),
      Text('Độ dài cột theo trị tuyệt đối • UTC+7',
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
