import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'brand.dart';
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
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF154360),
        scaffoldBackgroundColor: const Color(0xFFF4F6F8),
      ),
      home: const RoleSelectorScreen(),
    );
  }
}
