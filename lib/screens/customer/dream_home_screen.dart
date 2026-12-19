import 'package:material_ui/material_ui.dart';
import '../../models/afdd_models.dart';
import 'branch_log_screen.dart';

class DreamHomeScreen extends StatelessWidget {
  const DreamHomeScreen({super.key});

  final List<RoomBranch> _branches = const [
    RoomBranch(name: 'Phòng ngủ Master', deviceCode: 'YCAFDD-63', isNcClosed: true, status: ArcFaultStatus.normal),
    RoomBranch(name: 'Phòng khách', deviceCode: 'AFDD-B16', isNcClosed: true, status: ArcFaultStatus.normal),
    RoomBranch(name: 'Nhà bếp & Ăn', deviceCode: 'YCAFDD-63', isNcClosed: true, status: ArcFaultStatus.normal),
    RoomBranch(name: 'Phòng trẻ em', deviceCode: 'AFDD-B16', isNcClosed: true, status: ArcFaultStatus.normal),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dream Home', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF154360))),
            Text('An toàn điện gia đình', style: TextStyle(fontSize: 12, color: Colors.black54)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Nhật ký an toàn',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => BranchLogScreen(branches: _branches)));
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F8F5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.green.shade400),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_rounded, color: Colors.green.shade700, size: 36),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HỆ THỐNG AN TOÀN - BÌNH THƯỜNG', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0E6251))),
                    Text('0 sự cố hồ quang | 4 nhánh đang bảo vệ', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Nhánh bảo vệ AFDD theo phòng', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.45,
            ),
            itemCount: _branches.length,
            itemBuilder: (context, index) {
              final b = _branches[index];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                        const Icon(Icons.check_circle, color: Colors.green, size: 18),
                      ],
                    ),
                    Text(b.deviceCode, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    Text(
                      b.isNcClosed ? 'NC khép mạch (OK)' : 'NC hở mạch (TRIP)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: b.isNcClosed ? Colors.green.shade700 : Colors.red),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          const Text('Thông số điện năng (Smart Meter)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(child: _MeterCard(label: 'Công suất', value: '2.4 kW', icon: Icons.bolt, color: Colors.orange)),
              SizedBox(width: 8),
              Expanded(child: _MeterCard(label: 'Tiêu thụ', value: '12.8 kWh', icon: Icons.electric_meter, color: Colors.blue)),
              SizedBox(width: 8),
              Expanded(child: _MeterCard(label: 'Nhiệt độ tủ', value: '31°C', icon: Icons.thermostat, color: Colors.teal)),
            ],
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade400),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => BranchLogScreen(branches: _branches)));
            },
            icon: const Icon(Icons.call),
            label: const Text('Hỗ trợ khẩn cấp PCCC (114)', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _MeterCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _MeterCard({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
    );
  }
}
