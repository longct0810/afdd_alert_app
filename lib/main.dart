import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'brand.dart';
import 'app_theme.dart';
import 'screens/role_selector_screen.dart';
import 'notifications/notifications.dart';
import 'notifications/push_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const AfddAlertApp());
  unawaited(pushNotifications.initialize());
}

class AfddAlertApp extends StatefulWidget {
  final PushController? notifications;
  const AfddAlertApp({super.key, this.notifications});
  @override
  State<AfddAlertApp> createState() => _AfddAlertAppState();
}

class _AfddAlertAppState extends State<AfddAlertApp>
    with WidgetsBindingObserver {
  PushNotice? notice;
  bool notificationScheduled = false;
  PushController get controller => widget.notifications ?? pushNotifications;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller.addListener(_notificationChanged);
    _notificationChanged();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(controller.refresh());
    }
  }

  void _notificationChanged() {
    if (controller.pendingNotice == null || notificationScheduled) return;
    notificationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notificationScheduled = false;
      if (mounted) {
        final next = controller.takeNotice();
        if (next != null) setState(() => notice = next);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_notificationChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    debugShowCheckedModeBanner: false,
    theme: amissTheme(),
    home: const RoleSelectorScreen(),
    builder: (context, child) => Stack(
      children: [
        child!,
        if (notice != null) ...[
          const Positioned.fill(
            child: ModalBarrier(dismissible: false, color: Colors.black54),
          ),
          Center(
            child: SafeArea(
              child: AlertDialog(
                title: Text(notice!.title),
                content: SingleChildScrollView(child: Text(notice!.body)),
                actions: [
                  TextButton(
                    onPressed: () => setState(() => notice = null),
                    child: const Text('Đóng'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
