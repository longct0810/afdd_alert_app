import 'electrical.dart';
import 'art.dart';
import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'domain.dart';

class GridDashboard extends StatelessWidget {
  final Site site;
  final List<Incident> active;
  final Widget Function(Incident) event;
  final Widget Function(Asset) device;
  final bool Function(Asset) isPinned;
  final ValueChanged<Module> go;
  final List<(String, String)>? metrics;
  final List<Widget> information;
  const GridDashboard(
      {super.key,
      required this.site,
      required this.active,
      required this.event,
      required this.device,
      required this.isPinned,
      required this.go,
      this.metrics,
      this.information = const []});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final modules = site.access.keys.toList();
    final stats = metrics ??
        [
          (site.assets.length.toString(), 'Thiết bị'),
          (active.length.toString(), 'Đang mở'),
          (active.where((e) => e.urgent).length.toString(), 'Ưu tiên')
        ];
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          DecoratedBox(
              decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xff1140b6),
                    Color(0xff086ee8),
                    Color(0xff00a2cd)
                  ], begin: Alignment.bottomLeft, end: Alignment.topRight),
                  borderRadius: BorderRadius.circular(24)),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  child: Row(children: [
                    for (final (value, label) in stats)
                      Expanded(
                          child: Column(children: [
                        Text(value.padLeft(2, '0'),
                            style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        Text(label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13))
                      ]))
                  ]))),
          if (active.isNotEmpty) event(active.first),
          ...information,
          Row(children: [
            Expanded(child: heading('Phân hệ vận hành')),
            Text('${modules.length} nhóm',
                style: Theme.of(context).textTheme.bodySmall)
          ]),
          for (int i = 0; i < modules.length; i += 2)
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Expanded(child: tile(modules[i], dark)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: i + 1 < modules.length
                          ? tile(modules[i + 1], dark)
                          : const SizedBox())
                ])),
          if (site.assets.any(isPinned)) heading('Đã ghim'),
          for (final a in site.assets.where(isPinned)) device(a),
          if (active.length > 1) heading('Việc khác cần xử lý'),
          for (final e in active.skip(1)) event(e)
        ]);
  }

  Widget tile(Module m, bool dark) {
    final devices = site.devices(m);
    final count = active.where((e) => site.asset(e.device).module == m).length;
    final base = dark ? const Color(0xff152841) : Colors.white;
    return Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(21),
        color: base.withValues(alpha: .5),
        child: Ink(
            decoration: BoxDecoration(
                border: Border.all(
                    color: Colors.white.withValues(alpha: dark ? .22 : .86)),
                borderRadius: BorderRadius.circular(21),
                gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color.alphaBlend(
                          m.accent.withValues(alpha: dark ? .42 : .21), base),
                      base.withValues(alpha: .4)
                    ])),
            child: InkWell(
                onTap: () => go(m),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 7, 9, 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (count > 0)
                                            Badge.count(count: count),
                                          Text('${devices.length}',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 18,
                                                  color: dark
                                                      ? Colors.white
                                                      : m.accent)),
                                          const Text('thiết bị',
                                              style: TextStyle(fontSize: 11))
                                        ]))),
                            GridArt(m, size: 64)
                          ]),
                          Text(m.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  height: 1.2)),
                          const SizedBox(height: 5),
                          Align(
                              alignment: Alignment.centerLeft,
                              child: StatusMark(devices.firstOrNull?.status ??
                                  'Chưa có dữ liệu'))
                        ])))));
  }
}
