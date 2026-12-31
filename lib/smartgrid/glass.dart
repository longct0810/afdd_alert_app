import 'dart:ui' show ImageFilter;
import 'package:material_ui/material_ui.dart';

class Glass extends StatelessWidget {
  final Widget child;
  final Color? tint;
  final double radius;
  final bool blur;
  const Glass(this.child,
      {super.key, this.tint, this.radius = 24, this.blur = false});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final edge = BorderRadius.circular(radius);
    final pane = DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: edge,
            border: Border.all(color: scheme.outlineVariant),
            color: tint == null
                ? scheme.surfaceContainer
                : Color.alphaBlend(tint!.withValues(alpha: dark ? .10 : .04),
                    scheme.surfaceContainer)),
        child: Material(type: MaterialType.transparency, child: child));
    return DecoratedBox(
        decoration: BoxDecoration(borderRadius: edge, boxShadow: const [
          BoxShadow(
              color: Color(0x100c4088), blurRadius: 22, offset: Offset(0, 8))
        ]),
        child: ClipRRect(
            borderRadius: edge,
            child: blur
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: pane)
                : pane));
  }
}

class Sky extends StatelessWidget {
  final Widget child;
  const Sky(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
        color: Theme.of(context).colorScheme.surface, child: child);
  }
}
