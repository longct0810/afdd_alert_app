import 'dart:async';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/device_telemetry.dart';
import 'package:afdd_alert_app/smartgrid/scada_view.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class RefreshRepository extends StationsRepository {
  RefreshRepository()
      : super(const AuthUser(
            id: '7',
            displayName: 'Test',
            accountType: MobileAccountType.stationTechnician,
            accessToken: 'jwt'));
  Completer<List<Site>>? nextSites;
  Completer<List<DeviceReading>>? nextReadings;
  int deviceCalls = 0;
  int loadCalls = 0;
  List<Site> sites() => [
        Site(
            '001',
            'Test station',
            'Updated $deviceCalls',
            {Module.station: {}},
            [
              Asset('42', 'MBA device', Module.station, 'MBA', '$deviceCalls',
                  {}, []),
            ],
            [],
            const {'Cảnh báo': 'Relay trip'},
            summary: const {'P tổng': '100 kW'},
            alertCount: 1)
      ];
  List<DeviceReading> readings() => const [
        DeviceReading('5000', '', '230', ''),
        DeviceReading('5073', '', '0.9', ''),
      ];
  @override
  Future<Map<String, dynamic>> loadProfile() async => {};
  @override
  Future<List<Site>> load() async {
    loadCalls++;
    return nextSites == null ? sites() : await nextSites!.future;
  }

  @override
  Future<List<DeviceReading>> loadDeviceData(
      String code, String deviceId) async {
    deviceCalls++;
    return nextReadings == null ? readings() : await nextReadings!.future;
  }
}

void main() {
  testWidgets(
      'timer refresh retains detail, selected bay and scroll position, including on failure',
      (tester) async {
    final repo = RefreshRepository();
    await tester.pumpWidget(MaterialApp(home: GridShell(repository: repo)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MBA device'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Khoang hạ thế'));
    await tester.pumpAndSettle();
    final viewState = tester.state(find.byType(ScadaView));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(20);
    final offset = scroll.position.pixels;
    repo.nextSites = Completer<List<Site>>();
    repo.nextReadings = Completer<List<DeviceReading>>();
    await tester.pump(const Duration(seconds: 30));
    expect(repo.loadCalls, 2);
    expect(tester.state(find.byType(ScadaView)), same(viewState));
    expect(scroll.position.pixels, offset);
    repo.nextSites!.complete(repo.sites());
    await tester.pump();
    await tester.pump();
    expect(
        tester
            .widget<DeviceTelemetry>(find.byType(DeviceTelemetry))
            .refreshVersion,
        1);
    expect(repo.deviceCalls, 2);
    expect(tester.state(find.byType(ScadaView)), same(viewState));
    expect(find.text('230.000'), findsOneWidget);
    expect(scroll.position.pixels, offset);
    repo.nextReadings!.completeError(StateError('Network unavailable'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(ScadaView)), same(viewState));
    expect(find.text('230.000'), findsOneWidget);
    expect(find.textContaining('Đang hiển thị bản ghi trước'), findsOneWidget);
    repo.nextSites = Completer<List<Site>>();
    repo.nextReadings = Completer<List<DeviceReading>>();
    await tester.pump(const Duration(seconds: 30));
    repo.nextSites!.complete(repo.sites());
    await tester.pump();
    await tester.pump();
    expect(repo.loadCalls, 3);
    expect(
        tester
            .widget<DeviceTelemetry>(find.byType(DeviceTelemetry))
            .refreshVersion,
        2);
    expect(repo.deviceCalls, 3);
    repo.nextReadings!.complete(const [
      DeviceReading('5000', '', '231', ''),
      DeviceReading('5073', '', '1.2', ''),
    ]);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(ScadaView)), same(viewState));
    expect(find.text('231.000'), findsOneWidget);
    expect(find.text('230.000'), findsNothing);
    expect(scroll.position.pixels, offset);
    repo.nextSites = Completer<List<Site>>();
    await tester.pump(const Duration(seconds: 30));
    repo.nextSites!.completeError(StateError('Network unavailable'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(ScadaView)), same(viewState));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('station technician live overview shows API metrics and alarms',
      (tester) async {
    final repo = RefreshRepository();
    const user = AuthUser(
        id: '7',
        displayName: 'Test',
        accountType: MobileAccountType.stationTechnician,
        accessToken: 'jwt');
    await tester
        .pumpWidget(MaterialApp(home: GridShell(user: user, repository: repo)));
    await tester.pumpAndSettle();

    expect(find.text('Số liệu trạm'), findsOneWidget);
    expect(find.text('Cảnh báo'), findsWidgets);
    expect(find.text('Phân hệ vận hành'), findsOneWidget);
    expect(find.text('Relay trip'), findsOneWidget);
    expect(find.text('100 kW'), findsOneWidget);
    await tester.ensureVisible(find.text('Trạm thông minh').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trạm thông minh').first);
    await tester.pumpAndSettle();
    expect(find.text('MBA device'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
