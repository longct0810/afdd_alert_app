import 'package:material_ui/material_ui.dart';
import '../../models/afdd_models.dart';

class TicketDetailScreen extends StatelessWidget {
  final AfddIncident incident;
  const TicketDetailScreen({super.key, required this.incident});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF154360),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chi tiết Phiếu xử lý sự cố', style: TextStyle(fontSize: 16)),
            Text(incident.ticketId, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Địa chỉ hiện trường', style: TextStyle(fontSize: 12, color: Colors.black54)),
                  Text(incident.address, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Loại lỗi', style: TextStyle(fontSize: 12, color: Colors.black54)),
                            Text(incident.faultType, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Trạng thái cắt', style: TextStyle(fontSize: 12, color: Colors.black54)),
                            Text(incident.breakerStatus, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            tileColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: const Icon(Icons.qr_code_scanner, size: 32, color: Color(0xFF154360)),
            title: const Text('Xác minh hiện trường', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Quét mã QR dán trên tủ điện / thiết bị YCAFDD-63'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFFDEDEC),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.red,
                child: Icon(Icons.local_fire_department, color: Colors.white),
              ),
              title: Text('Đội 114: ${incident.teamAssigned}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Đã xuất phát - Đang di chuyển tới hiện trường', style: TextStyle(color: Colors.red)),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Tiến trình xử lý sự cố', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 12),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StepDot(label: 'Phát hiện\n(09:41)', isDone: true),
              _StepDot(label: 'Xác nhận\n(09:42)', isDone: true),
              _StepDot(label: 'Đang xử lý\n(09:44)', isDone: true),
              _StepDot(label: 'Nghiệm thu', isDone: false),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {},
                  child: const Text('Liên hệ Hiện trường'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF154360), foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Hoàn thành Phiếu'),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  final String label;
  final bool isDone;
  const _StepDot({required this.label, required this.isDone});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(isDone ? Icons.check_circle : Icons.radio_button_unchecked, color: isDone ? const Color(0xFF154360) : Colors.grey),
        const SizedBox(height: 4),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}
