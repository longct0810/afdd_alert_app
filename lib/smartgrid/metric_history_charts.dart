import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'components.dart';
import 'domain.dart';
import 'stations_repository.dart';

class DashboardMetricSeries {
  final int ioa;
  final String label;

  const DashboardMetricSeries(this.ioa, this.label);
}

class DashboardMetricDefinition {
  final String title;
  final String unit;
  final IconData icon;
  final bool energy;
  final List<DashboardMetricSeries> series;

  const DashboardMetricDefinition({
    required this.title,
    required this.unit,
    required this.icon,
    required this.energy,
    required this.series,
  });
}

const dashboardMetrics = [
  DashboardMetricDefinition(
    title: 'Công suất tác dụng',
    unit: 'kW',
    icon: Icons.bolt,
    energy: false,
    series: [
      DashboardMetricSeries(5073, 'Pha A'),
      DashboardMetricSeries(5074, 'Pha B'),
      DashboardMetricSeries(5075, 'Pha C'),
    ],
  ),
  DashboardMetricDefinition(
    title: 'Công suất phản kháng',
    unit: 'kVAR',
    icon: Icons.sync,
    energy: false,
    series: [
      DashboardMetricSeries(5076, 'Pha A'),
      DashboardMetricSeries(5077, 'Pha B'),
      DashboardMetricSeries(5078, 'Pha C'),
    ],
  ),
  DashboardMetricDefinition(
    title: 'Điện năng tác dụng',
    unit: 'kWh',
    icon: Icons.electric_bolt_outlined,
    energy: true,
    series: [
      DashboardMetricSeries(5800, 'Giao (+)'),
      DashboardMetricSeries(5801, 'Nhận (−)'),
      DashboardMetricSeries(5803, 'Tổng'),
    ],
  ),
  DashboardMetricDefinition(
    title: 'Điện năng phản kháng',
    unit: 'kvarh',
    icon: Icons.bolt_outlined,
    energy: true,
    series: [
      DashboardMetricSeries(5804, 'Giao (+)'),
      DashboardMetricSeries(5805, 'Nhận (−)'),
    ],
  ),
  DashboardMetricDefinition(
    title: 'Điện năng biểu kiến',
    unit: 'kVAh',
    icon: Icons.electrical_services,
    energy: true,
    series: [
      DashboardMetricSeries(5808, 'Giao (+)'),
      DashboardMetricSeries(5809, 'Nhận (−)'),
    ],
  ),
];

class DashboardHistoryBucket {
  final DateTime time;
  final Map<int, num> values;

  const DashboardHistoryBucket(this.time, this.values);
}

List<DashboardHistoryBucket> groupDashboardHistory(
  List<DashboardHistoryPoint> points,
  List<DashboardMetricSeries> series, {
  required bool energy,
}) {
  final ioas = series.map((item) => item.ioa).toSet();
  final samples = <int, Map<int, num?>>{
    for (final ioa in ioas) ioa: <int, num?>{},
  };
  final minutes = <int>{};
  for (final point in points) {
    if (!ioas.contains(point.ioa)) continue;
    final time = point.time.millisecondsSinceEpoch;
    samples[point.ioa]![time] = point.value;
    minutes.add(time ~/
        Duration.millisecondsPerMinute *
        Duration.millisecondsPerMinute);
  }

  final orderedSamples = <int, List<MapEntry<int, num?>>>{};
  final samplesByMinute = <int, Map<int, List<MapEntry<int, num?>>>>{};
  for (final ioa in ioas) {
    final ordered = samples[ioa]!.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    orderedSamples[ioa] = ordered;
    for (final sample in ordered) {
      final minute = sample.key ~/
          Duration.millisecondsPerMinute *
          Duration.millisecondsPerMinute;
      (samplesByMinute[minute] ??= {}).putIfAbsent(ioa, () => []).add(sample);
    }
  }

  final valuesByMinute = <int, Map<int, num>>{};
  for (final minute in minutes) {
    final values = <int, num>{};
    for (final ioa in ioas) {
      final minuteSamples = samplesByMinute[minute]?[ioa]
              ?.where((sample) => sample.value?.isFinite ?? false)
              .toList() ??
          const <MapEntry<int, num?>>[];
      if (minuteSamples.isNotEmpty) {
        if (energy) {
          values[ioa] = minuteSamples.last.value!;
        } else {
          values[ioa] = minuteSamples
                  .map((sample) => sample.value!)
                  .reduce((a, b) => a + b) /
              minuteSamples.length;
        }
        continue;
      }
      if (energy) continue;

      final measured = orderedSamples[ioa]!
          .where((sample) => sample.value?.isFinite ?? false)
          .toList();
      final target = minute + Duration.millisecondsPerMinute ~/ 2;
      var next = 0;
      while (next < measured.length && measured[next].key <= target) {
        next++;
      }
      if (next == 0 || next >= measured.length) continue;
      final left = measured[next - 1], right = measured[next];
      final gap = right.key - left.key;
      if (gap > const Duration(minutes: 2).inMilliseconds) continue;
      final ratio = (target - left.key) / gap;
      values[ioa] = left.value! + (right.value! - left.value!) * ratio;
    }
    valuesByMinute[minute] = values;
  }

  final sortedMinutes = minutes.toList()..sort();
  return [
    for (final minute in sortedMinutes)
      DashboardHistoryBucket(
        DateTime.fromMillisecondsSinceEpoch(minute, isUtc: true),
        valuesByMinute[minute]!,
      ),
  ];
}

class MeterHistoryChartsPage extends StatefulWidget {
  final Site site;
  final StationsRepository repository;

  const MeterHistoryChartsPage({
    super.key,
    required this.site,
    required this.repository,
  });

  @override
  State<MeterHistoryChartsPage> createState() => _MeterHistoryChartsPageState();
}

class _MeterHistoryChartsPageState extends State<MeterHistoryChartsPage> {
  String? selectedDevice;

  @override
  Widget build(BuildContext context) {
    final assets = widget.site.assets;
    if (assets.isEmpty) {
      return const Text('Chưa có thiết bị để xem biểu đồ.');
    }
    final asset =
        assets.where((item) => item.id == selectedDevice).firstOrNull ??
            assets.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Biểu đồ công suất và điện năng'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(asset.id),
          initialValue: asset.id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Thiết bị',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final item in assets)
              DropdownMenuItem(
                value: item.id,
                child: Text('${item.name} • ${item.id}',
                    overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => setState(() => selectedDevice = value),
        ),
        const SizedBox(height: 12),
        const Text('Chọn từng thông số để xem biểu đồ lịch sử theo thời gian.'),
        for (final metric in dashboardMetrics)
          Card(
            child: ListTile(
              leading: Icon(metric.icon, color: const Color(0xff126b64)),
              title: Text(metric.title),
              subtitle: Text(
                  '${metric.series.map((item) => item.label).join(' · ')}  •  ${metric.unit}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => _MetricHistoryDialog(
                  device: asset,
                  metric: metric,
                  repository: widget.repository,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MetricHistoryDialog extends StatefulWidget {
  final Asset device;
  final DashboardMetricDefinition metric;
  final StationsRepository repository;

  const _MetricHistoryDialog({
    required this.device,
    required this.metric,
    required this.repository,
  });

  @override
  State<_MetricHistoryDialog> createState() => _MetricHistoryDialogState();
}

class _MetricHistoryDialogState extends State<_MetricHistoryDialog> {
  int selectedDays = 2;
  late DateTime to = _dateOnly(DateTime.now());
  final GlobalKey _chartBoundaryKey = GlobalKey();
  Set<int> visibleIoas = {};
  List<DashboardHistoryPoint> points = [];
  List<DashboardHistoryBucket> buckets = [];
  _MetricChartSpot? selectedSpot;
  Object? error;
  bool loading = false;
  bool sharing = false;
  int requestVersion = 0;

  @override
  void initState() {
    super.initState();
    visibleIoas = {for (final item in widget.metric.series) item.ioa};
    unawaited(load());
  }

  DateTime get from => to.subtract(Duration(days: selectedDays - 1));

  Future<void> selectPeriod(int days) async {
    if (days == selectedDays) return;
    setState(() {
      selectedDays = days;
      to = _dateOnly(DateTime.now());
    });
    await load();
  }

  Future<void> load() async {
    final end = _dateOnly(DateTime.now());
    final start = end.subtract(Duration(days: selectedDays - 1));
    final version = ++requestVersion;
    setState(() {
      to = end;
      loading = true;
      error = null;
      points = [];
      buckets = [];
      selectedSpot = null;
    });
    try {
      final loaded = await widget.repository.loadDashboardHistory(
        widget.device.id,
        start,
        end,
        series: {
          for (final item in widget.metric.series) item.ioa: item.label,
        },
        unit: widget.metric.unit,
      );
      if (!mounted || version != requestVersion) return;
      setState(() {
        points = loaded;
        buckets = groupDashboardHistory(
          loaded,
          widget.metric.series,
          energy: widget.metric.energy,
        );
      });
    } catch (exception) {
      if (mounted && version == requestVersion) {
        setState(() => error = exception);
      }
    } finally {
      if (mounted && version == requestVersion) {
        setState(() => loading = false);
      }
    }
  }

  void toggleSeries(int ioa, bool visible) {
    setState(() {
      visibleIoas = {...visibleIoas};
      if (visible) {
        visibleIoas.add(ioa);
      } else {
        visibleIoas.remove(ioa);
      }
      selectedSpot = null;
    });
  }

  Future<void> shareChart() async {
    if (sharing || buckets.isEmpty) return;
    setState(() => sharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final renderObject = _chartBoundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('Không tìm thấy vùng biểu đồ để xuất ảnh.');
      }
      final image = await renderObject.toImage(pixelRatio: 3);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) {
          throw StateError('Không thể tạo ảnh PNG từ biểu đồ.');
        }
        final fileName =
            'bieudo_${widget.device.id}_${widget.metric.title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png';
        final imageFile = XFile.fromData(
          data.buffer.asUint8List(),
          name: fileName,
          mimeType: 'image/png',
        );
        await Share.shareXFiles(
          [imageFile],
          subject: 'Biểu đồ ${widget.metric.title}',
          text:
              '${widget.device.name} • ${_formatDate(from)} – ${_formatDate(to)}',
        );
      } finally {
        image.dispose();
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể chia sẻ biểu đồ: $exception')),
        );
      }
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              'Lịch sử ${widget.metric.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            leading: IconButton(
              tooltip: 'Đóng',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
            actions: [
              IconButton(
                tooltip: 'Chia sẻ biểu đồ PNG',
                onPressed: buckets.isEmpty || sharing ? null : shareChart,
                icon: sharing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.ios_share),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.device.name} • ${widget.device.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 2, label: Text('2 ngày')),
                          ButtonSegment(value: 7, label: Text('7 ngày')),
                        ],
                        selected: {selectedDays},
                        showSelectedIcon: false,
                        onSelectionChanged: (selection) =>
                            selectPeriod(selection.first),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_formatDate(from)} – ${_formatDate(to)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      error.toString(),
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                Expanded(
                  child: loading && buckets.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : !loading && error == null && buckets.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                    'Không có dữ liệu trong khoảng ngày đã chọn.'),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              children: [
                                if (loading) const LinearProgressIndicator(),
                                if (buckets.isNotEmpty) ...[
                                  RepaintBoundary(
                                    key: _chartBoundaryKey,
                                    child: Container(
                                      color:
                                          Theme.of(context).colorScheme.surface,
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            widget.metric.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${widget.device.name} • ${widget.device.id} • ${_formatDate(from)} – ${_formatDate(to)}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                          const SizedBox(height: 8),
                                          SizedBox(
                                            height: 320,
                                            child: LayoutBuilder(
                                              builder: (context, constraints) {
                                                final chartSize = Size(
                                                    constraints.maxWidth, 320);
                                                final painter =
                                                    _MetricHistoryPainter(
                                                  buckets: buckets,
                                                  series: widget.metric.series,
                                                  unit: widget.metric.unit,
                                                  visibleIoas: visibleIoas,
                                                );
                                                return Stack(
                                                  clipBehavior: Clip.hardEdge,
                                                  children: [
                                                    Positioned.fill(
                                                      child: GestureDetector(
                                                        key: const ValueKey(
                                                            'metric-history-plot'),
                                                        behavior:
                                                            HitTestBehavior
                                                                .opaque,
                                                        onTapUp: (details) {
                                                          setState(() =>
                                                              selectedSpot =
                                                                  painter
                                                                      .nearestSpot(
                                                                details
                                                                    .localPosition,
                                                                chartSize,
                                                              ));
                                                        },
                                                        child: CustomPaint(
                                                          key: const ValueKey(
                                                              'metric-history-chart'),
                                                          painter: painter,
                                                        ),
                                                      ),
                                                    ),
                                                    if (selectedSpot
                                                        case final spot?)
                                                      _buildSpotTooltip(
                                                        spot,
                                                        constraints.maxWidth,
                                                      ),
                                                  ],
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              for (final (index, series)
                                                  in widget
                                                      .metric.series.indexed)
                                                _HistoryLegend(
                                                  color: _historyColors[index %
                                                      _historyColors.length],
                                                  label: series.label,
                                                  selected: visibleIoas
                                                      .contains(series.ioa),
                                                  onSelected: (visible) =>
                                                      toggleSeries(
                                                    series.ioa,
                                                    visible,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            '${points.length} mẫu · ${buckets.length} thời điểm · UTC+7\n'
                                            '${widget.metric.energy ? 'Điện năng hiển thị giá trị cuối mỗi phút.' : 'Công suất hiển thị trung bình mỗi phút; nội suy khi hai mẫu cách nhau không quá 2 phút.'}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _buildSpotTooltip(_MetricChartSpot spot, double chartWidth) {
    const tooltipWidth = 188.0;
    final left = (spot.position.dx + 12)
        .clamp(8.0, math.max(8.0, chartWidth - tooltipWidth - 8))
        .toDouble();
    final top =
        (spot.position.dy < 76 ? spot.position.dy + 12 : spot.position.dy - 68)
            .clamp(8.0, 320 - 64)
            .toDouble();
    return Positioned(
      left: left,
      top: top,
      width: tooltipWidth,
      child: IgnorePointer(
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(spot.label, style: Theme.of(context).textTheme.labelLarge),
                Text('${spot.value.toStringAsFixed(3)} ${widget.metric.unit}'),
                Text(_formatTimestamp(spot.time),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';
}

String _formatTimestamp(DateTime utc) {
  final local = utc.add(const Duration(hours: 7));
  String pad(int value) => value.toString().padLeft(2, '0');
  return '${pad(local.day)}/${pad(local.month)}/${local.year} '
      '${pad(local.hour)}:${pad(local.minute)}';
}

const _historyColors = [
  Color(0xff0284c7),
  Color(0xffd97706),
  Color(0xff16a34a),
];

class _HistoryLegend extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  const _HistoryLegend({
    required this.color,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => FilterChip(
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        avatar: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: .35),
            shape: BoxShape.circle,
          ),
        ),
        label: Text(label),
        onSelected: onSelected,
      );
}

class _MetricChartSpot {
  final String label;
  final DateTime time;
  final num value;
  final Offset position;

  const _MetricChartSpot({
    required this.label,
    required this.time,
    required this.value,
    required this.position,
  });
}

class _MetricChartGeometry {
  final Rect plot;
  final double low, span;
  final int firstTime, timeSpan;

  const _MetricChartGeometry({
    required this.plot,
    required this.low,
    required this.span,
    required this.firstTime,
    required this.timeSpan,
  });

  Offset point(DateTime time, num value) => Offset(
        timeSpan == 0
            ? plot.center.dx
            : plot.left +
                plot.width *
                    (time.millisecondsSinceEpoch - firstTime) /
                    timeSpan,
        plot.bottom - plot.height * (value - low) / span,
      );
}

class _MetricHistoryPainter extends CustomPainter {
  final List<DashboardHistoryBucket> buckets;
  final List<DashboardMetricSeries> series;
  final String unit;
  final Set<int> visibleIoas;

  const _MetricHistoryPainter({
    required this.buckets,
    required this.series,
    required this.unit,
    required this.visibleIoas,
  });

  _MetricChartGeometry? _geometry(Size size) {
    const left = 54.0, right = 10.0, top = 14.0, bottom = 32.0;
    final plot =
        Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    final allValues = [
      for (final bucket in buckets)
        for (final item in series)
          if (visibleIoas.contains(item.ioa))
            if (bucket.values[item.ioa]?.isFinite ?? false)
              bucket.values[item.ioa]!,
    ];
    if (allValues.isEmpty) return null;
    var low = allValues.reduce(math.min).toDouble();
    var high = allValues.reduce(math.max).toDouble();
    if (low == high) {
      final padding = low == 0 ? 1.0 : low.abs() * .05;
      low -= padding;
      high += padding;
    }
    return _MetricChartGeometry(
      plot: plot,
      low: low,
      span: high - low,
      firstTime: buckets.first.time.millisecondsSinceEpoch,
      timeSpan: buckets.last.time.millisecondsSinceEpoch -
          buckets.first.time.millisecondsSinceEpoch,
    );
  }

  _MetricChartSpot? nearestSpot(Offset position, Size size) {
    final geometry = _geometry(size);
    if (geometry == null) return null;
    _MetricChartSpot? nearest;
    var nearestDistance = 24.0;
    for (final bucket in buckets) {
      for (final item in series) {
        if (!visibleIoas.contains(item.ioa)) continue;
        final value = bucket.values[item.ioa];
        if (value == null || !value.isFinite) continue;
        final spot = geometry.point(bucket.time, value);
        final distance = (position - spot).distance;
        if (distance <= nearestDistance) {
          nearestDistance = distance;
          nearest = _MetricChartSpot(
            label: item.label,
            time: bucket.time,
            value: value,
            position: spot,
          );
        }
      }
    }
    return nearest;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 54.0;
    final geometry = _geometry(size);
    if (geometry == null) return;
    final plot = geometry.plot;
    final high = geometry.low + geometry.span;
    const textStyle = TextStyle(
      color: Color(0xff64748b),
      fontSize: 10,
    );
    final gridPaint = Paint()
      ..color = const Color(0xffdbe3e7)
      ..strokeWidth = 1;
    for (var index = 0; index <= 3; index++) {
      final ratio = index / 3;
      final dy = plot.top + plot.height * ratio;
      canvas.drawLine(Offset(plot.left, dy), Offset(plot.right, dy), gridPaint);
      final value = high - geometry.span * ratio;
      _paintText(
        canvas,
        value.toStringAsFixed(1),
        Offset(0, dy - 7),
        textStyle,
        maxWidth: left - 6,
        align: TextAlign.right,
      );
    }
    for (final (seriesIndex, item) in series.indexed) {
      if (!visibleIoas.contains(item.ioa)) continue;
      final color = _historyColors[seriesIndex % _historyColors.length];
      final line = Paint()
        ..color = color
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      Path? path;
      for (var index = 0; index < buckets.length; index++) {
        final value = buckets[index].values[item.ioa];
        if (value == null || !value.isFinite) {
          if (path != null) canvas.drawPath(path, line);
          path = null;
          continue;
        }
        final point = geometry.point(buckets[index].time, value);
        if (path == null) {
          path = Path()..moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawCircle(point, 1.3, Paint()..color = color);
      }
      if (path != null) canvas.drawPath(path, line);
    }
    if (buckets.isNotEmpty) {
      _paintText(
        canvas,
        _formatTime(buckets.first.time),
        Offset(plot.left, plot.bottom + 8),
        textStyle,
        maxWidth: plot.width / 2,
      );
      if (buckets.length > 1) {
        _paintText(
          canvas,
          _formatTime(buckets.last.time),
          Offset(plot.center.dx, plot.bottom + 8),
          textStyle,
          maxWidth: plot.width / 2,
          align: TextAlign.right,
        );
      }
    }
    _paintText(
      canvas,
      unit,
      const Offset(2, 0),
      textStyle.copyWith(fontWeight: FontWeight.bold),
      maxWidth: left - 6,
    );
  }

  static String _formatTime(DateTime utc) {
    final local = utc.add(const Duration(hours: 7));
    String pad(int value) => value.toString().padLeft(2, '0');
    return '${pad(local.day)}/${pad(local.month)} '
        '${pad(local.hour)}:${pad(local.minute)}';
  }

  static void _paintText(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    required double maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _MetricHistoryPainter oldDelegate) =>
      buckets != oldDelegate.buckets ||
      series != oldDelegate.series ||
      unit != oldDelegate.unit ||
      visibleIoas != oldDelegate.visibleIoas;
}
