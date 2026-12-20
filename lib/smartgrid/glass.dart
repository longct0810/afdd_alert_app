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
    final base = Theme.of(context).colorScheme.surfaceContainer;
    final edge = BorderRadius.circular(radius);
    final pane = DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: edge,
            border: Border.all(
                color: Colors.white.withValues(alpha: dark ? .2 : .86),
                width: 1.3),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                      (tint ?? Colors.white).withValues(
                          alpha: tint != null
                              ? .14
                              : dark
                                  ? .08
                                  : .5),
                      base.withValues(alpha: .8)),
                  Color.alphaBlend(
                      (tint ?? Colors.lightBlue)
                          .withValues(alpha: tint != null ? .10 : .03),
                      base.withValues(alpha: .64))
                ])),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [
                        Color(0xff153966),
                        Color(0xff091526),
                        Color(0xff192a4b)
                      ]
                    : const [
                        Color(0xffa7dfff),
                        Color(0xffe5f7ff),
                        Color(0xffd7dfff),
                        Color(0xffb6f3ea)
                      ])),
        child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: RadialGradient(
                    center: const Alignment(.94, -.63),
                    radius: .63,
                    colors: [
                  Colors.white.withValues(alpha: dark ? .08 : .74),
                  Colors.white.withValues(alpha: 0)
                ])),
            child: child));
  }
}
