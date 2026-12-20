import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afdd_alert_app/smartgrid/electrical.dart';

void main() {
  testWidgets('Contact, trip and telemetry loss are distinct', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: Column(children: [
      StatusMark('Đóng'),
      StatusMark('Mở'),
      StatusMark('Cắt bảo vệ'),
      StatusMark('Thiếu tín hiệu')
    ]))));
    for (final icon in [
      Icons.toggle_on_rounded,
      Icons.toggle_off_outlined,
      Icons.flash_off_rounded,
      Icons.cloud_off_outlined
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
  });
  testWidgets('Missing A is not a zero reading', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: ElectricalReadings(
                {'B Điện áp': '231 V', 'C Điện áp': '229 V'}))));
    expect(find.text('Thiếu'), findsOneWidget);
    expect(find.text('0 V'), findsNothing);
    expect(find.text('231 V'), findsOneWidget);
  });
}
