import 'dart:convert';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/device_telemetry.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
      'device readings render and reload replaces data with empty state',
      (tester) async {
    var calls = 0;
    final repo = StationsRepository(
        const AuthUser(
            id: '7',
            displayName: 'Test',
            accountType: MobileAccountType.stationTechnician,
            accessToken: 'jwt'), client: MockClient((_) async {
      calls++;
      return http.Response(
          jsonEncode(calls == 1
              ? [
                  [
                    'MBA',
                    42,
                    100,
                    22.5,
                    '21/12/2026 10:00:00',
                    0.1,
                    'Temperature'
                  ]
                ]
              : []),
          200);
    }));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DeviceTelemetry(
                repository: repo, stationCode: '001', deviceId: '42'))));
    await tester.pumpAndSettle();
    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('22.5'), findsOneWidget);
    await tester.tap(find.text('Tải lại dữ liệu'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('22.5'), findsNothing);
    expect(find.text('Chưa có dữ liệu cho thiết bị này.'), findsOneWidget);
  });
}
