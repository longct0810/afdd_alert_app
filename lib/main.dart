import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'brand.dart';
import 'app_theme.dart';
import 'screens/role_selector_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const AfddAlertApp());
}

class AfddAlertApp extends StatelessWidget {
  const AfddAlertApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: amissTheme(),
      home: const RoleSelectorScreen(),
    );
  }
}
