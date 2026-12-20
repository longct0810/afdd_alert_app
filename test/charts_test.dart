import 'package:afdd_alert_app/smartgrid/charts.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Select a sample, change metric and toggle chart style',
      (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: TrendCard([
      Trend('Tải', '%', ['08h', '09h'], <int>[30, 70]),
      Trend('Nhiệt', '°C', ['08h', '09h'], [45, 48.5])
    ]))));
    expect(find.text('70 %'), findsOneWidget);
    await t.tap(find.byTooltip('Mốc trước'));
    await t.pumpAndSettle();
    expect(find.text('30 %'), findsOneWidget);
    await t.tap(find.text('Nhiệt'));
    await t.pumpAndSettle();
    expect(find.text('48,5 °C'), findsOneWidget);
    await t.tap(find.byTooltip('Xem biểu đồ cột'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Xem biểu đồ đường'), findsOneWidget);
  });
  test('Missing sample labels are never matched to invented hours', () {
    expect(const Trend('V', 'V', ['08h'], [1, 2]).usable, isFalse);
  });
}
