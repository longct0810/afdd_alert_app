import 'package:material_ui/material_ui.dart';

const appName = 'Amiss Mobile';
const appVersion = 'v5.1.14-hotfixm';

class AmissLogo extends StatelessWidget {
  const AmissLogo({super.key, this.size = 46});
  final double size;

  @override
  Widget build(BuildContext context) => Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : Colors.transparent,
          ),
          child: Image.asset('assets/amiss.png',
              width: size,
              height: size,
              cacheWidth: (size * 4).round(),
              filterQuality: FilterQuality.high,
              semanticLabel: appName),
        ),
      );
}
