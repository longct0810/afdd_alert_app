import 'electrical.dart';
import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'domain.dart';

class ModuleOverview extends StatelessWidget {
  final Module module;
  final Site site;
  final ValueChanged<Asset> open;
  const ModuleOverview(this.module, this.site, this.open, {super.key});
  @override
  Widget build(BuildContext context) {
    final devices = site.devices(module);
    if (devices.isEmpty) {
      return const Text('Chưa có thiết bị trong phạm vi này.');
    }
    final a = devices.first;
    return switch (module) {
      Module.aerial => Feeder(devices.toList(), open),
      Module.underground =>
        Panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sơ đồ nhất thứ • ${a.id}'),
          const SizedBox(height: 20),
          const Divider(height: 2, thickness: 3),
          Tiles([
            for (final r in a.readings.entries)
              Column(children: [
                const Text('│'),
                StatusMark(r.value),
                const Text('│'),
                Text(r.key)
              ])
          ])
        ])),
      Module.station => Column(children: [
          Panel(Column(children: [
            SizedBox.square(
                dimension: 90,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(
                      child: CircularProgressIndicator(
                          value: a.series.isEmpty ? 0 : a.series.last / 100,
                          strokeWidth: 9,
                          backgroundColor:
                              Colors.blueGrey.withValues(alpha: .2))),
                  Text(a.status)
                ])),
            ElectricalReadings(a.readings)
          ]))
        ]),
      Module.balance =>
        Panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${a.name} • ${a.status}'),
          line('Pha', 'Trước → Sau'),
          for (final (i, r) in a.readings.entries.indexed)
            if (i < a.series.length) ...[
              Reading(r.key, '${r.value} → ${a.series[i]} A'),
              LinearProgressIndicator(
                  value: ((int.tryParse(r.value.split(' ').first) ?? 0) / 150)
                      .clamp(0, 1),
                  color: phaseColors[r.key]?.withValues(alpha: .42),
                  minHeight: 7),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                  value: (a.series[i] / 150).clamp(0, 1),
                  color: phaseColors[r.key],
                  minHeight: 7),
              const SizedBox(height: 8)
            ],
          const Text(
              'Nhạt • Trước chuyển pha   /   Đậm • Sau\nThang đo 0–150 A')
        ])),
      Module.meter => Column(children: [
          Panel(Column(children: [
            Reading(a.name, a.status),
            ElectricalReadings(a.readings),
            for (final d in devices.skip(1)) ...[
              const Icon(Icons.south),
              line(d.name, d.status),
              ElectricalReadings(d.readings)
            ]
          ]))
        ]),
      Module.safety => Column(children: [
          for (final d in devices)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                    Column(children: [
                      Text(d.name),
                      StatusMark(d.status),
                      const Divider(),
                      ElectricalReadings(d.readings)
                    ]),
                    tap: () => open(d)))
        ]),
    };
  }
}

class Feeder extends StatelessWidget {
  final List<Asset> devices;
  final ValueChanged<Asset> open;
  const Feeder(this.devices, this.open, {super.key});
  @override
  Widget build(BuildContext context) =>
      Panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Sơ đồ tuyến • Vị trí minh họa'),
        SizedBox(
            height: 210,
            child: CustomPaint(
                painter: _RoutePainter(),
                child: Stack(children: [
                  for (final (i, d) in devices.take(3).indexed)
                    Align(
                        alignment: [
                          const Alignment(-.92, .7),
                          const Alignment(0, -.8),
                          const Alignment(.92, .35)
                        ][i],
                        child: FilledButton.tonal(
                            onPressed: () => open(d), child: Text(d.id)))
                ])))
      ]));
}

class _RoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.blueGrey.withValues(alpha: .2)
      ..strokeWidth = 7;
    canvas.clipRect(Offset.zero & size);
    for (double i = -200; i < size.width + 200; i += 55) {
      canvas.drawLine(Offset(i, 0), Offset(i + 100, size.height), p);
    }
    for (double i = 10; i < size.height + 120; i += 55) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i - 110), p);
    }
    canvas.drawPath(
        Path()
          ..moveTo(size.width * .16, 160)
          ..lineTo(size.width * .5, 40)
          ..lineTo(size.width * .84, 134),
        p
          ..color = Colors.teal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => false;
}
