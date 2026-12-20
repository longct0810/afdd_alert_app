import 'package:material_ui/material_ui.dart';
import 'domain.dart';

extension GridColor on Module {
  Color get accent => const [
        Color(0xff1765ee),
        Color(0xff098660),
        Color(0xffd66900),
        Color(0xff7942dc),
        Color(0xff007e99),
        Color(0xffd73557)
      ][index];
}

// The six illustrations share one 3 × 2 atlas and one decoded image.
class GridArt extends StatelessWidget {
  final Module module;
  final double size;
  const GridArt(this.module, {super.key, this.size = 72});
  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: size,
      child: ClipRect(
          child: OverflowBox(
              minWidth: size * 3,
              maxWidth: size * 3,
              minHeight: size * 2,
              maxHeight: size * 2,
              alignment:
                  Alignment(module.index % 3 - 1.0, module.index < 3 ? -1 : 1),
              child: Image.asset('assets/grid.png',
                  excludeFromSemantics: true,
                  filterQuality: FilterQuality.medium))));
}

class GridScene extends StatelessWidget {
  const GridScene({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
      height: 126,
      width: 310,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        Positioned(
            left: 15, bottom: 6, child: GridArt(Module.aerial, size: 116)),
        Positioned(
            right: 20, bottom: 6, child: GridArt(Module.underground, size: 94)),
        Positioned(bottom: 0, child: GridArt(Module.station, size: 103)),
      ]));
}

class StationStrip extends StatelessWidget {
  final List<Site> sites;
  final int index;
  final String profile;
  final ValueChanged<int> select;
  final VoidCallback? area;
  const StationStrip(
      this.sites, this.index, this.profile, this.select, this.area,
      {super.key});
  @override
  Widget build(BuildContext context) {
    final site = sites[index];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: InkWell(
                onTap: sites.length < 2
                    ? null
                    : () async {
                        final value = await showModalBottomSheet<int>(
                            context: context,
                            showDragHandle: true,
                            useSafeArea: true,
                            builder: (ctx) => SafeArea(
                                    child:
                                        ListView(shrinkWrap: true, children: [
                                  const ListTile(
                                      title: Text('Chọn trạm',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 21))),
                                  for (final (i, s) in sites.indexed)
                                    ListTile(
                                        leading: const GridArt(Module.station,
                                            size: 44),
                                        title: Text(s.title),
                                        subtitle:
                                            Text('${s.assets.length} thiết bị'),
                                        trailing: i == index
                                            ? const Icon(Icons.check_circle)
                                            : null,
                                        onTap: () => Navigator.pop(ctx, i))
                                ])));
                        if (value != null && context.mounted) select(value);
                      },
                child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(children: [
                      Flexible(
                          child: Text(site.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16))),
                      if (sites.length > 1)
                        const Icon(Icons.keyboard_arrow_down)
                    ])))),
        if (area != null)
          TextButton(onPressed: area, child: const Text('Toàn khu vực'))
      ]),
      Text('$profile  ·  ${site.updated}',
          style: Theme.of(context).textTheme.bodySmall)
    ]);
  }
}
