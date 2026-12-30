import 'package:afdd_alert_app/app_theme.dart';
import 'package:afdd_alert_app/screens/login_screen.dart';
import 'package:afdd_alert_app/screens/role_selector_screen.dart';
import 'package:afdd_alert_app/smartgrid/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_session_test.dart' show MemoryAuthSessionStore;

void main() {
  for (final size in [
    const Size(375, 812),
    const Size(430, 932),
    const Size(812, 375),
    const Size(768, 1024)
  ]) {
    testWidgets('entry screens reflow at $size with large text',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final screen in <Widget>[
        RoleSelectorScreen(sessionStore: MemoryAuthSessionStore()),
        LoginScreen(sessionStore: MemoryAuthSessionStore()),
      ]) {
        await tester.pumpWidget(MaterialApp(
          theme: amissTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                disableAnimations: true),
            child: child!,
          ),
          home: screen,
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final action = find
            .text(screen is LoginScreen ? 'ĐĂNG NHẬP' : 'ĐĂNG NHẬP HỆ THỐNG');
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
  for (final brightness in Brightness.values) {
    testWidgets('shared panel remains readable in $brightness', (tester) async {
      final theme = amissTheme(brightness: brightness);
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: const Scaffold(body: Panel(Text('Theo dõi cảnh báo')))));
      await tester.pumpAndSettle();
      final foreground = theme.colorScheme.onSurface.computeLuminance();
      final background = theme.colorScheme.surfaceContainer.computeLuminance();
      final ratio = foreground > background
          ? (foreground + .05) / (background + .05)
          : (background + .05) / (foreground + .05);
      expect(ratio, greaterThanOrEqualTo(4.5));
      expect(tester.takeException(), isNull);
    });
  }
}
