import 'package:material_ui/material_ui.dart';

typedef AfddRegistration = ({
  String imei,
  String deviceId,
  String location,
});

const _installationLocations = [
  'Phòng khách',
  'Phòng bếp',
  'Phòng ngủ',
  'Phòng làm việc',
  'Phòng trẻ em',
  'Hành lang',
  'Khác',
];

class AddAfddDeviceDialog extends StatefulWidget {
  const AddAfddDeviceDialog({super.key});

  @override
  State<AddAfddDeviceDialog> createState() => _AddAfddDeviceDialogState();
}

class _AddAfddDeviceDialogState extends State<AddAfddDeviceDialog> {
  final formKey = GlobalKey<FormState>();
  final imeiController = TextEditingController();
  final idController = TextEditingController();
  final otherLocationController = TextEditingController();
  String? selectedLocation;

  @override
  void dispose() {
    imeiController.dispose();
    idController.dispose();
    otherLocationController.dispose();
    super.dispose();
  }

  void submit() {
    if (!formKey.currentState!.validate()) return;
    final location = selectedLocation == 'Khác'
        ? otherLocationController.text.trim()
        : selectedLocation!;
    Navigator.pop(
      context,
      (
        imei: imeiController.text.trim(),
        deviceId: idController.text.trim(),
        location: location,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Khai báo thiết bị AFDD'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: imeiController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'IMEI'),
                  validator: _validateDigits,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: idController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'ID thiết bị / số công tơ'),
                  validator: _validateDigits,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(selectedLocation),
                  initialValue: selectedLocation,
                  decoration:
                      const InputDecoration(labelText: 'Vị trí lắp đặt'),
                  items: [
                    for (final location in _installationLocations)
                      DropdownMenuItem(
                        value: location,
                        child: Text(location),
                      ),
                  ],
                  validator: (value) =>
                      value == null ? 'Vui lòng chọn vị trí lắp đặt' : null,
                  onChanged: (value) =>
                      setState(() => selectedLocation = value),
                ),
                if (selectedLocation == 'Khác') ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: otherLocationController,
                    decoration: const InputDecoration(labelText: 'Vị trí khác'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Vui lòng nhập vị trí lắp đặt'
                        : null,
                  ),
                ],
                const SizedBox(height: 8),
                const Text(
                    'Ứng dụng sẽ đăng ký topic HES/AMI/{IMEI}/{ID thiết bị}.'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: submit,
            child: const Text('Đăng ký'),
          ),
        ],
      );
}

String? _validateDigits(String? value) {
  if (value == null || value.trim().isEmpty) return 'Vui lòng nhập giá trị';
  if (!RegExp(r'^\d+$').hasMatch(value.trim())) {
    return 'Chỉ nhập chuỗi số';
  }
  return null;
}
