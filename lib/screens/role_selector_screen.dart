import '../smartgrid/art.dart';
import '../brand.dart';
import '../smartgrid/grid_shell.dart';
import '../smartgrid/mock_repository.dart';
import 'package:material_ui/material_ui.dart';
import '../models/afdd_models.dart';
import 'login_screen.dart';

class RoleSelectorScreen extends StatelessWidget {
  const RoleSelectorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                Color(0xffb6e3ff),
                Color(0xffeff7ff),
                Colors.white
              ])),
          child: SafeArea(
              child: Center(
                  child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: SingleChildScrollView(
                  child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AmissLogo(size: 80),
                  const SizedBox(height: 8),
                  const Text(appName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          color: Color(0xff083c91))),
                  const Text('Psmart × Infras Consult   •   $appVersion',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xff265492))),
                  const SizedBox(height: 12),
                  const Center(child: GridScene()),
                  const SizedBox(height: 18),
                  _RoleCard(
                    title: 'NGƯỜI QUẢN LÝ (EVN / PCCC)',
                    subtitle: 'Giám sát lưới điện và xử lý sự kiện',
                    icon: Icons.admin_panel_settings,
                    color: const Color(0xFF155DD4),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const LoginScreen(role: UserRole.manager),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RoleCard(
                    title: 'NGƯỜI DÙNG ĐIỆN (DREAM HOME)',
                    subtitle:
                        'An toàn điện gia đình, nhánh phòng & thông số công tơ',
                    icon: Icons.home_rounded,
                    color: const Color(0xFF008476),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const LoginScreen(role: UserRole.customer),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('TRẢI NGHIỆM DỮ LIỆU MẪU',
                      style: TextStyle(
                          color: Color(0xff334771),
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                  const SizedBox(height: 10),
                  Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final p in Profile.values)
                          FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xffe0edff),
                                  foregroundColor: const Color(0xff114da8)),
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => GridShell(profile: p))),
                              child: Text(p.title))
                      ]),
                ],
              )),
            ),
          )))),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios,
                color: Colors.white70, size: 16),
          ],
        ),
      ),
    );
  }
}
