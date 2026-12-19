import 'package:material_ui/material_ui.dart';
import '../../models/afdd_models.dart';

class BranchLogScreen extends StatelessWidget {
  final List<RoomBranch> branches;
  const BranchLogScreen({super.key, required this.branches});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Nhật ký an toàn & Sự cố', style: TextStyle(fontSize: 17, color: Color(0xFF154360))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle, color: Colors.green),
              title: Text('Tự kiểm tra AFDD Phòng ngủ Master'),
              subtitle: Text('Hôm nay 09:15 • Trạng thái: Tốt (OK)'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.warning_amber, color: Colors.orange),
              title: Text('Cảnh báo quá tải nhẹ'),
              subtitle: Text('Hôm qua 18:20 • Đã tự điều chỉnh'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.wifi, color: Colors.blue),
              title: Text('Kiểm tra kết nối Gateway Wi-Fi/4G'),
              subtitle: Text('08/12/2026 • Kết nối ổn định'),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade400),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hướng dẫn an toàn khi AFDD nhảy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                SizedBox(height: 8),
                Text('1. Không tự ý gạt lại aptomat khi chưa rõ nguyên nhân.'),
                Text('2. Kiểm tra các ổ cắm, phích cắm, dây điện khu vực báo lỗi.'),
                Text('3. Liên hệ đội kỹ thuật hoặc hotline nếu phát hiện mùi khét.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
