import 'package:afdd_alert_app/smartgrid/scada_view.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('binary points follow SmartGrid polarity and reject invalid values', () {
    const point = ScadaPoint(3101, 'Dao cắt tải', switchStates);
    expect(
        scadaValue(point, const DeviceReading('3101', '', '0', '')), 'CLOSE');
    expect(scadaValue(point, const DeviceReading('3101', '', '1', '')), 'OPEN');
    expect(scadaValue(point, const DeviceReading('3101', '', '2', '')), '—');
    expect(scadaValue(point, null), '—');
    const alarm = ScadaPoint(3000, 'Rò điện', alarmStates);
    expect(scadaValue(alarm, const DeviceReading('3000', '', '0', '')),
        'Có cảnh báo');
    expect(scadaValue(alarm, const DeviceReading('3000', '', 'NaN', '')), '—');
    expect(scadaSections('RTU'), isEmpty);
  });

  test('power and THD tables combine both columns with correct phase IOAs', () {
    final sections = scadaSections('MBA');
    final power = sections.singleWhere((s) => s.title == 'Công suất');
    expect(power.columns, ['Pha', 'P (kW)', 'Q (kVAR)']);
    expect(power.rows.map((r) => r.map((p) => p.ioa).toList()).toList(), [
      [5073, 5076],
      [5074, 5077],
      [5075, 5078]
    ]);
    final thd =
        sections.singleWhere((s) => s.title == 'THD điện áp & dòng điện');
    expect(thd.columns, ['Pha', 'THD U (%)', 'THD I (%)']);
    expect(thd.rows.map((r) => r.map((p) => p.ioa).toList()).toList(), [
      [5200, 5500],
      [5300, 5600],
      [5400, 5700]
    ]);
    expect(scadaTab(thd.title), 'Chất lượng điện năng');
  });

  test(
      'dynamic RTU bays include status-only and noncontiguous measurement bays',
      () {
    final sections = scadaSections('RTU', const [
      DeviceReading('0', '', '2', ''),
      DeviceReading('16443', '', '230', ''), // LBS 3, UA
      DeviceReading('16501', '', '231', ''), // LBS 5, UA
    ]);
    expect(sections.map((s) => s.tab).toSet(),
        {'Ngăn LBS 1', 'Ngăn LBS 3', 'Ngăn LBS 5'});
    final lbs3 = sections.singleWhere((s) => s.title == 'Đo lường LBS 3');
    expect(lbs3.rows.first.map((p) => p.ioa).toList(), [16443, 16446, 16458]);
    final status = sections.first.rows.first.first;
    expect(scadaValue(status, const DeviceReading('0', '', '2', '')), 'OPEN');
    expect(scadaValue(status, const DeviceReading('0', '', '0', '')), '—');
  });

  testWidgets('all detected LBS tabs render beyond two bays', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ScadaView(deviceType: 'RTU', readings: [
      DeviceReading('16385', '', '230', ''),
      DeviceReading('16414', '', '231', ''),
      DeviceReading('16443', '', '232', ''),
    ])))));
    await tester.pumpAndSettle();
    for (final i in [1, 2, 3]) {
      expect(find.widgetWithText(Tab, 'Ngăn LBS $i'), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(Tab, 'Ngăn LBS 3'));
    await tester.pumpAndSettle();
    expect(find.text('232.000'), findsOneWidget);
    expect(find.text('230.000'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'MBA snapshot shows phase panel without unrelated RMU panels at mobile width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: ScadaView(deviceType: 'MBA', readings: [
                      DeviceReading(
                          '5000', 'UA', '237.3', '21/12/2026 10:00:00'),
                      DeviceReading('3000', 'Leak', '0', '21/12/2026 10:00:00'),
                    ]))))));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Tab, 'Khoang hạ thế'), findsOneWidget);
    expect(find.widgetWithText(Tab, 'Chất lượng điện năng'), findsNothing);
    expect(find.text('237.300'), findsOneWidget);
    expect(find.text('21/12 10:00'), findsWidgets);
    expect(find.text('IOA 5000'), findsNothing);
    expect(find.text('Có cảnh báo'), findsOneWidget);
    expect(find.text('Ngăn máy cắt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('environment table matches technical typography and short times',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ScadaView(deviceType: 'MBA', readings: [
      DeviceReading('5000', 'UA', '237.3', '23/12/2026 22:16:08'),
      DeviceReading(
          '1011', 'Nhiệt độ môi trường', '17.3', '23/12/2026 22:15:56'),
      DeviceReading('3000', 'Rò điện', '1', '23/12/2026 22:14:57'),
      DeviceReading('3001', 'Cửa khoang', '1', '23/12/2026 22:13:01'),
    ])))));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Khoang hạ thế'));
    await tester.pumpAndSettle();

    expect(find.text('23/12 22:16'), findsOneWidget);
    expect(find.text('23/12 22:15'), findsOneWidget);
    expect(find.text('23/12 22:14'), findsOneWidget);
    expect(find.text('23/12 22:13'), findsOneWidget);
    expect(find.text('IOA 1011'), findsNothing);
    expect(find.textContaining('Bản ghi (UTC+7):'), findsNothing);
    final environmentLabel =
        tester.widget<Text>(find.text('Nhiệt độ môi trường (°C)'));
    final sectionHeading =
        tester.widget<Text>(find.text('Môi trường & giám sát'));
    expect(
        environmentLabel.style?.fontFamily, sectionHeading.style?.fontFamily);
    expect(environmentLabel.style?.fontSize, 13);
    final tables = tester.widgetList<DataTable>(find.byType(DataTable));
    expect(tables, hasLength(2));
    final themeFont = Theme.of(tester.element(find.byType(DataTable).first))
        .textTheme
        .bodyMedium
        ?.fontFamily;
    expect(tables.map((table) => table.dataTextStyle?.fontFamily),
        everyElement(themeFont));
    expect(tester.takeException(), isNull);
  });

  testWidgets('measurement table uses distinct light and dark palettes',
      (tester) async {
    Widget screen(ThemeData theme) => MaterialApp(
        theme: theme,
        home: const Scaffold(
            body: SingleChildScrollView(
                child: ScadaView(deviceType: 'MBA', readings: [
          DeviceReading('5000', 'UA', '237.3', '21/12/2026 10:00:00'),
        ]))));

    await tester.pumpWidget(screen(ThemeData.light()));
    await tester.pumpAndSettle();
    var table = tester.widget<DataTable>(find.byType(DataTable).first);
    expect(table.headingRowColor!.resolve({}), const Color(0xff24364a));
    expect(table.rows[0].color!.resolve({}), Colors.white);
    expect(table.rows[1].color!.resolve({}), const Color(0xffedf2f7));

    await tester.pumpWidget(screen(ThemeData.dark()));
    await tester.pumpAndSettle();
    table = tester.widget<DataTable>(find.byType(DataTable).first);
    expect(table.headingRowColor!.resolve({}), const Color(0xff111a25));
    expect(table.rows[0].color!.resolve({}), const Color(0xff0d1520));
    expect(table.rows[1].color!.resolve({}), const Color(0xff121e2a));
    expect(tester.takeException(), isNull);
  });
  testWidgets('station without valid bay readings hides bay tabs',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child:
                    ScadaView(deviceType: 'MBA', includeBays: true, readings: [
      DeviceReading('5000', '', '230', ''),
      DeviceReading('3101', '', '—', ''),
      DeviceReading('3408', '', '', '')
    ])))));
    expect(find.text('230.000'), findsOneWidget);
    expect(find.textContaining('Ngăn '), findsNothing);
  });
  testWidgets('three status icons per row on narrow screens', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 300,
                child: SingleChildScrollView(
                    child: ScadaView(
                        deviceType: 'RMU',
                        readings: [DeviceReading('3301', '', '0', '')]))))));
    final icons = find.byIcon(Icons.help_outline);
    expect(icons, findsNWidgets(5));
    double y(int index) => tester.getCenter(icons.at(index)).dy;
    expect(y(2), y(0));
    expect(y(3), greaterThan(y(2)));
    expect(y(4), y(3));
    expect(tester.takeException(), isNull);
  });
  testWidgets('bay tabs switch visible data', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ScadaView(deviceType: 'RMU', readings: [
      DeviceReading('3101', '', '1', ''),
      DeviceReading('3120', '', '0', ''),
      DeviceReading('3408', '', '123', ''),
      DeviceReading('3400', '', '1.23', ''),
    ])))));
    await tester.pumpAndSettle();
    expect(find.text('Dao cắt tải'), findsOneWidget);
    expect(find.text('Máy cắt'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Ngăn máy cắt'));
    await tester.pumpAndSettle();
    expect(find.text('Dao cắt tải'), findsNothing);
    expect(find.text('Máy cắt'), findsOneWidget);
    expect(find.text('CLOSE'), findsOneWidget);
    expect(find.byIcon(Icons.toggle_on), findsOneWidget);
    expect(find.text('123.000'), findsOneWidget);
    expect(find.text('1.230'), findsOneWidget);
    await tester.drag(find.text('Máy cắt'), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(find.text('Dao cắt tải'), findsOneWidget);
    await tester.drag(find.text('Dao cắt tải'), const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(find.text('Máy cắt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
