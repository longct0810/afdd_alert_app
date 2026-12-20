import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'domain.dart';
import 'glass.dart';

List<Trend> trendsFor(Iterable<Asset> assets) => [
      for (final a in assets) ...[
        if (a.series.length >= 2 &&
            (a.module == Module.station || a.module == Module.meter))
          Trend(
              a.module == Module.station
                  ? 'Mức mang tải'
                  : 'Phụ tải trung bình',
              a.module == Module.station ? '%' : 'kW',
              [
                for (int i = 0; i < a.series.length; i++)
                  '${(i + 4).toString().padLeft(2, '0')}h'
              ],
              a.series),
        ...a.trends.where((t) => t.usable)
      ]
    ];

String number(num value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

class TrendCard extends StatefulWidget {
  final List<Trend> trends;
  const TrendCard(this.trends, {super.key});
  @override
  State<TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<TrendCard> {
  int metric = 0;
  int? sample;
  bool bars = false;
  @override
  Widget build(BuildContext context) {
    if (widget.trends.isEmpty) return const SizedBox.shrink();
    final t = widget.trends[metric.clamp(0, widget.trends.length - 1)];
    final v = List<num>.of(t.values);
    final i = (sample ?? v.length - 1).clamp(0, v.length - 1);
    final min = v.reduce(math.min), max = v.reduce(math.max);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? const Color(0xff63ebfb) : const Color(0xff095fd5);
    final secondary = dark ? const Color(0xff98bfff) : const Color(0xff009fa6);
    final lower = bars ? math.min(0, min) : min;
    final upper = bars ? math.max(0, max) : max;
    void pick(int n) => setState(() => sample = n.clamp(0, v.length - 1));
    return Glass(
        Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(
                            widget.trends.length > 1
                                ? 'Xu hướng giám sát'
                                : t.title,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800))),
                    IconButton.filledTonal(
                        tooltip: bars ? 'Xem biểu đồ đường' : 'Xem biểu đồ cột',
                        onPressed: () => setState(() => bars = !bars),
                        icon: Icon(
                            bars ? Icons.show_chart : Icons.bar_chart_rounded))
                  ]),
                  if (widget.trends.length > 1)
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final (j, trend) in widget.trends.indexed)
                            Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(trend.title),
                                    selected: j == metric,
                                    onSelected: (_) => setState(() {
                                          metric = j;
                                          sample = null;
                                        })))
                        ])),
                  Row(children: [
                    Expanded(
                        child: Text('${number(v[i])} ${t.unit}',
                            style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w800,
                                fontSize: 25))),
                    IconButton(
                        tooltip: 'Mốc trước',
                        onPressed: i > 0 ? () => pick(i - 1) : null,
                        icon: const Icon(Icons.chevron_left)),
                    Text(t.labels[i],
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                        tooltip: 'Mốc sau',
                        onPressed: i < v.length - 1 ? () => pick(i + 1) : null,
                        icon: const Icon(Icons.chevron_right))
                  ]),
                  SizedBox(
                      height: 140,
                      child: LayoutBuilder(builder: (context, c) {
                        void pointer(Offset o) => pick(
                            ((o.dx - 12) / (c.maxWidth - 24) * (v.length - 1))
                                .round());
                        return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => pointer(d.localPosition),
                            onHorizontalDragUpdate: (d) =>
                                pointer(d.localPosition),
                            child: CustomPaint(
                                size: Size.infinite,
                                painter: _Plot(v, i, bars, color, secondary,
                                    lower, upper)));
                      })),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final j in {
                          0,
                          if (v.length > 3) v.length ~/ 2,
                          v.length - 1
                        })
                          Text(t.labels[j],
                              style: Theme.of(context).textTheme.bodySmall)
                      ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final (label, n) in [
                      ('Thấp nhất', min),
                      ('Trung bình', v.reduce((a, b) => a + b) / v.length),
                      ('Cao nhất', max)
                    ])
                      Expanded(
                          child: Column(children: [
                        Text(label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall),
                        Text(number(n),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16))
                      ]))
                  ])
                ])),
        blur: true);
  }
}

class _Plot extends CustomPainter {
  final List<num> values;
  final int index;
  final bool bars;
  final Color color, secondary;
  final num low, high;
  _Plot(this.values, this.index, this.bars, this.color, this.secondary,
      this.low, this.high);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..isAntiAlias = true;
    final step = (s.width - 24) / (values.length - 1);
    double y(num v) => high == low
        ? s.height / 2
        : 12 + (s.height - 24) * (high - v) / (high - low);
    final points = [
      for (final (j, n) in values.indexed) Offset(12 + step * j, y(n))
    ];
    final selected = points[index];
    for (int i = 0; i < 4; i++) {
      final dy = 12 + (s.height - 24) * i / 3;
      c.drawLine(Offset(0, dy), Offset(s.width, dy),
          p..color = color.withValues(alpha: .13));
    }
    if (bars) {
      final width = math.min(22.0, step * .65);
      for (final (j, point) in points.indexed) {
        final rect = Rect.fromLTRB(
            point.dx - width / 2,
            math.min(y(0), point.dy),
            point.dx + width / 2,
            math.max(y(0), point.dy));
        c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)),
            p..color = j == index ? color : secondary.withValues(alpha: .52));
      }
    } else {
      final path = Path()..addPolygon(points, false);
      final rect = Offset.zero & s;
      p.color = Colors.white;
      c.drawPath(
          Path.from(path)
            ..lineTo(points.last.dx, s.height)
            ..lineTo(12, s.height)
            ..close(),
          p
            ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  secondary.withValues(alpha: .42),
                  color.withValues(alpha: 0)
                ]).createShader(rect));
      c.drawPath(
          path,
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round
            ..shader =
                LinearGradient(colors: [color, secondary]).createShader(rect));
      p
        ..shader = null
        ..style = PaintingStyle.fill;
      for (final point in points) {
        c.drawCircle(point, 3, p..color = color);
      }
    }
    c.drawLine(
        Offset(selected.dx, 0),
        Offset(selected.dx, s.height),
        Paint()
          ..color = color.withValues(alpha: .45)
          ..strokeWidth = 1.4);
    c.drawCircle(selected, 11, p..color = color.withValues(alpha: .18));
    c.drawCircle(selected, 7, p..color = Colors.white);
    c.drawCircle(selected, 4.5, p..color = color);
  }

  @override
  bool shouldRepaint(_Plot old) =>
      values != old.values ||
      index != old.index ||
      bars != old.bars ||
      color != old.color;
}

class EventRing extends StatelessWidget {
  final Site site;
  const EventRing(this.site, {super.key});
  @override
  Widget build(BuildContext context) {
    final total = site.events.length;
    final closed = site.events.where((e) => e.stage == Stage.closed).length;
    final urgent =
        site.events.where((e) => e.urgent && e.stage != Stage.closed).length;
    final items = [
      ('Ưu tiên đang mở', urgent, Colors.redAccent),
      ('Đang mở khác', total - closed - urgent, Colors.blue),
      ('Đã đóng', closed, Colors.teal)
    ];
    return Panel(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('Tình hình xử lý'),
      const SizedBox(height: 16),
      Row(children: [
        SizedBox.square(
            dimension: 86,
            child: Stack(alignment: Alignment.center, children: [
              for (final (i, _) in items.indexed)
                SizedBox.expand(
                    child: CircularProgressIndicator(
                        strokeWidth: 10,
                        value: total == 0
                            ? 0
                            : items
                                    .take(3 - i)
                                    .fold<int>(0, (sum, t) => sum + t.$2) /
                                total,
                        color: items[2 - i].$3,
                        backgroundColor: i == 0
                            ? Colors.blueGrey.withValues(alpha: .2)
                            : Colors.transparent)),
              Text('$total',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 24))
            ])),
        const SizedBox(width: 20),
        Expanded(
            child: Column(children: [
          for (final item in items)
            Row(children: [
              Icon(Icons.circle, size: 10, color: item.$3),
              const SizedBox(width: 5),
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(item.$1))),
              Text('${item.$2}',
                  style: const TextStyle(fontWeight: FontWeight.bold))
            ])
        ]))
      ])
    ]));
  }
}
