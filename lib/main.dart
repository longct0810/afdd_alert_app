import 'package:material_ui/material_ui.dart';
import 'screens/role_selector_screen.dart';

void main() {
  runApp(const AfddAlertApp());
}

class AfddAlertApp extends StatelessWidget {
  const AfddAlertApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Psmart AFDD Alert',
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
