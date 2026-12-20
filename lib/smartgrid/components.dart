import 'glass.dart';
import 'package:material_ui/material_ui.dart';
import 'domain.dart';

extension ModuleIcon on Module {
  IconData get icon => switch (this) {
        Module.aerial => Icons.electric_bolt,
        Module.underground => Icons.account_tree_outlined,
        Module.station => Icons.factory_outlined,
        Module.balance => Icons.balance,
        Module.meter => Icons.speed,
        Module.safety => Icons.shield_outlined
      };
}

class Panel extends StatelessWidget {
  const Panel(this.child, {super.key, this.tap, this.tint});
  final Widget child;
  final VoidCallback? tap;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    return Glass(
        tint: tint,
        InkWell(
            onTap: tap,
            child: Padding(padding: const EdgeInsets.all(16), child: child)));
  }
}

Widget heading(String t) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(t,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)));
Widget line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(child: Text(title)),
      Flexible(
          child: Text(value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold)))
    ]));
Widget link(String title, String sub, IconData icon, VoidCallback tap,
        {Color? tint}) =>
    Panel(
        Row(children: [
          Icon(icon, color: tint),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(sub)
              ])),
          const Icon(Icons.chevron_right, size: 18)
        ]),
        tap: tap,
        tint: tint);

class Tiles extends StatelessWidget {
  final List<Widget> items;
  const Tiles(this.items, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final n =
            (c.maxWidth / (150 * MediaQuery.textScalerOf(context).scale(1)))
                .floor()
                .clamp(1, 3);
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final w in items)
            SizedBox(width: (c.maxWidth - 10 * (n - 1)) / n, child: w)
        ]);
      });
}
