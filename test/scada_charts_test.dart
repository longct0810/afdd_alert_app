import 'dart:convert';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/scada_charts.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
      'chart device selection loads and displays only selected readings',
      (tester) async {
    var calls = 0;
    final repo = StationsRepository(
        const AuthUser(
            id: '7',
            displayName: 'Test',
            accountType: MobileAccountType.stationTechnician,
            accessToken: 'jwt'), client: MockClient((request) async {
      calls++;
      expect(jsonDecode(request.body), {'code': '001'});
      return http.Response(
          jsonEncode([
            ['MBA', 42, 5000, 237.3, ''],
            ['MBA', 43, 5000, 220.5, ''],
          ]),
          200);
    }));
    const site = Site('001', 'Test', '', {}, [
      Asset('42', 'MBA 1', Module.station, 'MBA', '', {}, []),
      Asset('43', 'MBA 2', Module.station, 'MBA', '', {}, []),
    ], [], {});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: DeviceChartsPage(site: site, repository: repo)))));
    await tester.pumpAndSettle();
    expect(find.text('237.300'), findsOneWidget);
    expect(find.text('220.500'), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MBA 2 • 43').last);
    await tester.pumpAndSettle();
    expect(find.text('237.300'), findsNothing);
    expect(find.text('220.500'), findsOneWidget);
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });
}
