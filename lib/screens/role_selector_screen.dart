import '../smartgrid/art.dart';
import '../brand.dart';
import '../services/auth_repository.dart';
import '../smartgrid/grid_shell.dart';
import '../smartgrid/domain.dart';
import '../smartgrid/mock_repository.dart';
import '../services/auth_session_store.dart';
import '../smartgrid/stations_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'login_screen.dart';

class RoleSelectorScreen extends StatefulWidget {
  final AuthSessionStore sessionStore;
  final GridRepository Function(AuthUser)? repositoryBuilder;
  const RoleSelectorScreen(
      {super.key,
      this.sessionStore = const DeviceAuthSessionStore(),
      this.repositoryBuilder});

  @override
  State<RoleSelectorScreen> createState() => _RoleSelectorScreenState();
}

class _RoleSelectorScreenState extends State<RoleSelectorScreen> {
  bool _restoring = true;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _restoring = true;
      _restoreError = null;
    });
    try {
      final user = await widget.sessionStore.readSession();
      if (!mounted) return;
      if (user != null) {
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (_) => GridShell(
                    user: user,
                    sessionStore: widget.sessionStore,
                    repository: widget.repositoryBuilder?.call(user) ??
                        StationsRepository(user),
                    profile: switch (user.accountType) {
                      MobileAccountType.allBranches => Profile.manager,
                      MobileAccountType.stationTechnician => Profile.technician,
                      MobileAccountType.ami => Profile.ami,
                      MobileAccountType.dreamHome => Profile.home,
                    })));
        return;
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() =>
            _restoreError = 'Không thể khôi phục phiên đăng nhập: $error');
      }
    }
    if (mounted) setState(() => _restoring = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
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
                    title: 'ĐĂNG NHẬP HỆ THỐNG',
                    subtitle:
                        'Hệ thống xác định phạm vi theo loại tài khoản của bạn',
                    icon: Icons.admin_panel_settings,
                    color: const Color(0xFF155DD4),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LoginScreen(
                            sessionStore: widget.sessionStore,
                            repositoryBuilder: widget.repositoryBuilder),
                      ),
                    ),
                  ),
                  if (_restoreError != null) ...[
                    const SizedBox(height: 12),
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(children: [
                              Text(_restoreError!,
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                              TextButton(
                                  onPressed: _restoreSession,
                                  child: const Text('Thử khôi phục lại'))
                            ])))
                  ],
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
