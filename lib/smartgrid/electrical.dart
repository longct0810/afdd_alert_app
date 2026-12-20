import 'package:material_ui/material_ui.dart';

const phaseColors = {
  'A': Color(0xffffc400),
  'B': Color(0xff16af59),
  'C': Color(0xffef3947),
  'N': Color(0xff8494ab),
  'L': Color(0xff397de8)
};

class StatusMark extends StatelessWidget {
  final String value;
  const StatusMark(this.value, {super.key});
  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (value.trim().toLowerCase()) {
      'đóng' || 'closed' || 'close' => (Icons.toggle_on_rounded, Colors.red),
      'mở' || 'cắt' || 'open' => (Icons.toggle_off_outlined, Colors.green),
      'trip' || 'nhảy bảo vệ' || 'cắt bảo vệ' => (
          Icons.flash_off_rounded,
          Colors.orange
        ),
      'thiếu tín hiệu' ||
      'chưa có dữ liệu' ||
      'mất kết nối' ||
      'offline' ||
      'không xác định' ||
      'unknown' =>
        (Icons.cloud_off_outlined, Colors.blueGrey),
      'trực tuyến' || 'bình thường' => (
          Icons.check_circle_outline,
          Colors.teal
        ),
      'tự động' => (Icons.autorenew_rounded, Colors.indigo),
      final s when s.contains('hồ quang') => (
          Icons.warning_amber_rounded,
          Colors.deepOrange
        ),
      _ => (Icons.speed_rounded, Colors.blue)
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? color.shade200 : color.shade900;
    return Semantics(
        label: 'Trạng thái',
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: color.withValues(alpha: dark ? .20 : .10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 19, color: ink),
              const SizedBox(width: 4),
              Flexible(
                  child: Text(value,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ink)))
            ])));
  }
}

IconData metricIcon(String label, String v) {
  final s = label.toLowerCase();
  if (s.contains('cửa')) return Icons.door_front_door_outlined;
  if (s.contains('nguồn')) return Icons.battery_charging_full;
  if (s.contains('kết nối') || s.contains('truyền') || s.contains('kênh')) {
    return Icons.sensors;
  }
  if (s.contains('cos')) return Icons.speed;
  if (s.contains('thd') || v.endsWith('Hz')) return Icons.graphic_eq;
  if (v.endsWith('°C')) return Icons.thermostat;
  if (v.endsWith('V')) return Icons.bolt;
  if (v.endsWith('A') && !v.endsWith('VA')) return Icons.waves;
  if (v.endsWith('Wh')) return Icons.electric_meter_outlined;
  if (v.endsWith('W') || v.endsWith('VA') || v.endsWith('var')) {
    return Icons.offline_bolt_outlined;
  }
  if (s.contains('bảo vệ')) return Icons.shield_outlined;
  if (s.contains('lần')) return Icons.history;
  return Icons.analytics_outlined;
}

class Reading extends StatelessWidget {
  final String label, value;
  const Reading(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) {
    final phase = label.replaceFirst('Pha ', '').split(' ').first;
    final color = phaseColors[phase];
    final symbol = metricIcon(label, value);
    final tint = symbol == Icons.thermostat
        ? Colors.deepOrange
        : symbol == Icons.waves
            ? Colors.teal
            : Theme.of(context).colorScheme.primary;
    final state = label == 'Trạng thái' ||
        label == 'Tiếp điểm' ||
        label.startsWith('Cáp ') ||
        label == 'MBA' ||
        label == 'Dự phòng' ||
        value == 'Chưa có dữ liệu';
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          if (color != null)
            Container(
                width: 25,
                height: 25,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(8)),
                child: Text(phase,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: phase == 'A' ? Colors.black : Colors.white)))
          else
            Icon(symbol, size: 20, color: tint),
          const SizedBox(width: 8),
          Expanded(
              child: Text(
                  color == null
                      ? label
                      : label == phase || label == 'Pha $phase'
                          ? 'Dòng điện'
                          : label.replaceFirst('Pha ', '').substring(2),
                  style: const TextStyle(fontSize: 13))),
          const SizedBox(width: 6),
          Flexible(
              child: state
                  ? StatusMark(value)
                  : Text(value,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontWeight: FontWeight.w700,
                          color: color == null
                              ? null
                              : Theme.of(context).colorScheme.onSurface)))
        ]));
  }
}

class ElectricalReadings extends StatelessWidget {
  final Map<String, String> values;
  const ElectricalReadings(this.values, {super.key});
  @override
  Widget build(BuildContext context) {
    const keys = ['Điện áp', 'Dòng điện', 'Công suất'];
    final groups = keys
        .where((k) => ['A', 'B', 'C'].any((p) => values.containsKey('$p $k')))
        .toList();
    return Column(children: [
      for (final k in groups) ...[
        Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 7),
            child: Row(children: [
              Icon(
                  switch (k) {
                    'Điện áp' => Icons.bolt,
                    'Dòng điện' => Icons.waves,
                    _ => Icons.offline_bolt_outlined
                  },
                  size: 18,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 5),
              Text(k, style: const TextStyle(fontWeight: FontWeight.w600))
            ])),
        Row(children: [
          for (final p in ['A', 'B', 'C'])
            Expanded(
                child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        color: phaseColors[p]!.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12)),
                    child: Column(children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.circle, size: 11, color: phaseColors[p]),
                        const SizedBox(width: 4),
                        Text(p)
                      ]),
                      Text(values['$p $k'] ?? 'Thiếu',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontFeatures: [FontFeature.tabularFigures()]))
                    ])))
        ])
      ],
      for (final r in values.entries)
        if (!groups.any((k) => ['A', 'B', 'C'].any((p) => r.key == '$p $k')))
          Reading(r.key, r.value)
    ]);
  }
}
