import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'push_controller.dart';

class NotificationSettingsScreen extends StatefulWidget {
  final PushController controller;
  const NotificationSettingsScreen({super.key, required this.controller});
  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thông báo Firebase')),
    body: AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final status = !c.supported
            ? 'Phiên bản này chưa hỗ trợ thông báo trên nền tảng hiện tại.'
            : c.busy
            ? 'Đang cập nhật…'
            : c.canReceive
            ? 'Đã bật nhận thông báo'
            : c.permission == PushPermission.denied
            ? 'Quyền thông báo đang bị tắt. Bạn có thể bật lại trong Cài đặt ứng dụng của điện thoại.'
            : 'Chưa bật nhận thông báo';
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.notifications_active_outlined, size: 48),
            const SizedBox(height: 16),
            Text(
              status,
              key: const ValueKey('push-status'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Nhận thông báo Firebase trên thiết bị này. Mã FCM dùng để gửi thử từ Firebase Console hoặc đăng ký thiết bị với SmartGrid.',
            ),
            if (c.canReceive) ...[
              const SizedBox(height: 12),
              Text(
                c.registered
                    ? 'Đã đăng ký thiết bị nhận thông báo với SmartGrid.'
                    : 'Chưa đăng ký thiết bị với SmartGrid. Đăng nhập rồi làm mới để đồng bộ.',
              ),
            ],
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Text(c.error!, key: const ValueKey('push-error')),
            ],
            const SizedBox(height: 20),
            if (c.supported) ...[
              if (!c.canReceive)
                FilledButton.icon(
                  key: const ValueKey('push-enable'),
                  onPressed: c.busy ? null : c.enable,
                  icon: const Icon(Icons.notifications_outlined),
                  label: const Text('Bật nhận thông báo'),
                ),
              OutlinedButton.icon(
                onPressed: c.busy ? null : c.refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Làm mới trạng thái'),
              ),
              if (c.canReceive)
                TextButton(
                  onPressed: c.busy ? null : c.disable,
                  child: const Text('Tắt nhận thông báo Firebase'),
                ),
            ],
            if (c.canReceive && c.token?.isNotEmpty == true) ...[
              const Divider(height: 32),
              const Text('Mã FCM của điện thoại'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('push-copy-token'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: c.token!));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã sao chép mã FCM.')),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Sao chép mã FCM'),
              ),
              ExpansionTile(
                title: const Text('Xem mã FCM'),
                children: [SelectableText(c.token!)],
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Trong Firebase Console: Messaging → tạo thông báo → Send test message → dán mã FCM. Trên web, hãy cho phép thông báo trong trình duyệt và mở ứng dụng qua HTTPS.',
            ),
          ],
        );
      },
    ),
  );
}

class NotificationSettingsTile extends StatelessWidget {
  final PushController controller;
  const NotificationSettingsTile({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: const Text('Thông báo Firebase'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NotificationSettingsScreen(controller: controller),
        ),
      ),
    ),
  );
}
