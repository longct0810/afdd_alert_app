import 'package:material_ui/material_ui.dart';

import '../models/afdd_models.dart';
import '../services/auth_repository.dart';
import '../services/auth_session_store.dart';
import 'customer/branch_log_screen.dart';
import 'customer/dream_home_screen.dart';
import 'manager/manager_dashboard.dart';
import 'manager/ticket_detail_screen.dart';
import 'role_selector_screen.dart';
import '../widgets/personal_account_view.dart';

class AppShellScreen extends StatefulWidget {
  final AuthUser user;
  final AuthSessionStore sessionStore;

  const AppShellScreen(
      {super.key,
      required this.user,
      this.sessionStore = const DeviceAuthSessionStore()});

  @override
  State<AppShellScreen> createState() => _AppShellScreenState();
}

class _AppShellScreenState extends State<AppShellScreen> {
  int _selectedIndex = 0;

  bool get _isManager => widget.user.role == UserRole.manager;

  List<Widget> get _pages => _isManager
      ? [
          const ManagerDashboardScreen(),
          const _ManagerIncidentsPage(),
          _AccountPage(user: widget.user, sessionStore: widget.sessionStore),
        ]
      : [
          const DreamHomeScreen(),
          const BranchLogScreen(branches: _homeBranches),
          _AccountPage(user: widget.user, sessionStore: widget.sessionStore),
        ];

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final labels = _isManager
        ? const ['Tổng quan', 'Phiếu sự cố', 'Tài khoản']
        : const ['Trang chủ', 'Nhật ký', 'Tài khoản'];
    final icons = _isManager
        ? const [
            Icons.dashboard_outlined,
            Icons.assignment_outlined,
            Icons.person_outline,
          ]
        : const [
            Icons.home_outlined,
            Icons.history,
            Icons.person_outline,
          ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: List.generate(
          labels.length,
          (index) => NavigationDestination(
            icon: Icon(icons[index]),
            label: labels[index],
          ),
        ),
      ),
    );
  }
}

const List<RoomBranch> _homeBranches = [
  RoomBranch(
    name: 'Phòng ngủ Master',
    deviceCode: 'YCAFDD-63',
    isNcClosed: true,
    status: ArcFaultStatus.normal,
  ),
  RoomBranch(
    name: 'Phòng khách',
    deviceCode: 'AFDD-B16',
    isNcClosed: true,
    status: ArcFaultStatus.normal,
  ),
  RoomBranch(
    name: 'Nhà bếp & Ăn',
    deviceCode: 'YCAFDD-63',
    isNcClosed: true,
    status: ArcFaultStatus.normal,
  ),
  RoomBranch(
    name: 'Phòng trẻ em',
    deviceCode: 'AFDD-B16',
    isNcClosed: true,
    status: ArcFaultStatus.normal,
  ),
];

class _ManagerIncidentsPage extends StatelessWidget {
  const _ManagerIncidentsPage();

  @override
  Widget build(BuildContext context) {
    const incident = AfddIncident(
      ticketId: '#AFDD-2026-081',
      locationName: 'Nhà máy May Alpha - Nhánh 3',
      address: 'Số 45 Trần Hưng Đạo, Hoàn Kiếm, Hà Nội',
      deviceCode: 'YCAFDD-63',
      faultType: 'Hồ quang nối tiếp (Series Arc)',
      breakerStatus: 'Đã tự động cắt (NC Open)',
      detectedAt: '09:41:05',
      teamAssigned: 'Đội phản ứng nhanh số 2',
      stepProgress: 2,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Phiếu sự cố'),
        backgroundColor: const Color(0xFF154360),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFDEDEC),
                child: Icon(Icons.warning_amber, color: Colors.red),
              ),
              title: Text(incident.locationName),
              subtitle: Text('${incident.ticketId} • ${incident.detectedAt}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const TicketDetailScreen(incident: incident),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountPage extends StatelessWidget {
  final AuthUser user;
  final AuthSessionStore sessionStore;

  const _AccountPage({required this.user, required this.sessionStore});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tài khoản'),
        backgroundColor: const Color(0xFF154360),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PersonalAccountView(
            displayName: user.displayName,
            accountType: user.accountType.label,
            sections: [
              const PersonalAccountSection(
                title: 'Kết nối',
                icon: Icons.cloud_outlined,
                children: [
                  ListTile(
                    leading: Icon(Icons.cloud_off_outlined),
                    title: Text('Kết nối API'),
                    subtitle: Text(
                        'Đã đăng nhập SmartGrid. Dữ liệu thiết bị là dữ liệu mẫu.'),
                  ),
                ],
              ),
              PersonalAccountSection(
                title: 'Tài khoản',
                icon: Icons.manage_accounts_outlined,
                children: [
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Đăng xuất'),
                    onTap: () async {
                      try {
                        await sessionStore.clearSession();
                      } on Exception catch (error) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content:
                                Text('Không thể xóa phiên đăng nhập: $error')));
                        return;
                      }
                      if (!context.mounted) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              RoleSelectorScreen(sessionStore: sessionStore),
                        ),
                        (_) => false,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
