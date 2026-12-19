import 'package:material_ui/material_ui.dart';
import '../../models/afdd_models.dart';
import 'ticket_detail_screen.dart';

class ManagerDashboardScreen extends StatelessWidget {
  const ManagerDashboardScreen({super.key});

  final AfddIncident _activeIncident = const AfddIncident(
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF154360),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HES - EVN / PCCC', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('TRUNG TÂM GIÁM SÁT HỒ QUANG', style: TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.notifications_active), onPressed: () {}),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: const Color(0xFFD6EAF8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.blueGrey.shade200),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.map_rounded, size: 48, color: Color(0xFF2E86C1)),
                      SizedBox(height: 8),
                      Text('Bản đồ điểm lắp đặt & cảnh báo thời gian thực', style: TextStyle(color: Color(0xFF154360))),
                    ],
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.red.shade700, borderRadius: BorderRadius.circular(20)),
                    child: const Text('1 Điểm báo động', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _StatBox(title: 'ĐANG CÓ SỰ CỐ', value: '01', color: Colors.red.shade700)),
              const SizedBox(width: 8),
              Expanded(child: _StatBox(title: 'ĐÃ TIẾP NHẬN', value: '01', color: Colors.orange.shade800)),
              const SizedBox(width: 8),
              Expanded(child: _StatBox(title: 'AN TOÀN', value: '1,248', color: Colors.green.shade700)),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            color: const Color(0xFFFDEDEC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.red.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: Colors.red),
                          SizedBox(width: 6),
                          Text('SỰ CỐ HỒ QUANG', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      Text(_activeIncident.detectedAt, style: const TextStyle(color: Colors.black54, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Trạm/Cơ sở: ${_activeIncident.locationName}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('Mã thiết bị: ${_activeIncident.deviceCode} (${_activeIncident.breakerStatus})', style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF154360), foregroundColor: Colors.white),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => TicketDetailScreen(incident: _activeIncident)),
                            );
                          },
                          child: const Text('XÁC MINH SỰ CỐ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => TicketDetailScreen(incident: _activeIncident)),
                            );
                          },
                          child: const Text('ĐIỀU PHỐI ĐỘI 114'),
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Expanded(child: _MetricTile(label: 'SLA phản hồi', value: '< 60s', icon: Icons.timer)),
              SizedBox(width: 12),
              Expanded(child: _MetricTile(label: 'Thời gian cắt', value: '0.12s', icon: Icons.flash_off)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  const _StatBox({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Colors.black54)),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _MetricTile({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF154360)),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
              Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}
