import 'dart:convert';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const user = AuthUser(
      id: '7',
      displayName: 'Operator',
      accountType: MobileAccountType.stationTechnician,
      accessToken: 'jwt');
  test(
      'reuses login token for profile, directory and summary without inventing device readings',
      () async {
    final paths = <String>[];
    final repo = StationsRepository(user, client: MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer jwt');
      paths.add(request.url.path);
      final station = {
        'code': '001',
        'name': 'Trạm Hà',
        'groupName': 'Nhóm 1',
        'devices': [
          {'id_thietbi': '42', 'name': 'MBA', 'loaithietbi': 'MBA'}
        ]
      };
      final body = switch (request.url.path) {
        '/api/account/me' => {
            'displayName': 'Hà',
            'avatarUrl': 'data:image/png;base64,AA=='
          },
        '/api/stations' => {
            'stations': [station]
          },
        '/api/stations/overview' => {
            'stations': [
              {
                ...station,
                'state': 'fresh',
                'lastSeen': DateTime.now().millisecondsSinceEpoch,
                'power': 123.4,
                'voltage': 220,
                'currents': [1, 2, 3],
                'temperature': null,
                'alarms': ['Relay trip']
              }
            ]
          },
        _ => throw StateError('Unexpected path'),
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    }));
    expect((await repo.loadProfile())['displayName'], 'Hà');
    final site = (await repo.load()).single;
    expect(site.title, 'Trạm Hà');
    expect(site.summary['P tổng'], '123.4 kW');
    expect(site.summary['Nhiệt độ cao nhất'], '—');
    expect(site.reports['Cảnh báo'], 'Relay trip');
    expect(site.assets.single.readings, isEmpty);
    expect(site.access.values.single, isEmpty);
    expect(paths.toSet(),
        {'/api/account/me', '/api/stations', '/api/stations/overview'});
  });
  test(
      'getData posts station code with JWT and filters device without rescaling',
      () async {
    final repo = StationsRepository(user, client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/sodomotsoi/getData');
      expect(request.headers['authorization'], 'Bearer jwt');
      expect(jsonDecode(request.body), {'code': '001'});
      return http.Response(
          jsonEncode([
            ['MBA', 42, 100, 22.5, '21/12/2026 10:00:00', 0.1, 'Nhiệt độ'],
            ['MBA', 99, 100, 999, '', 1, 'Thiết bị khác'],
            ['MBA', 42, 101, null, '', 1],
            ['invalid'],
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    final rows = await repo.loadDeviceData('001', '42');
    expect(rows.length, 2);
    expect(rows.first.name, 'Nhiệt độ');
    expect(rows.first.value, '22.5');
    expect(rows.first.time, '21/12/2026 10:00:00');
    expect(rows.last.name, 'IOA 101');
    expect(rows.last.value, '—');
    expect(await repo.loadDeviceData('001', 'missing'), isEmpty);
  });
  test('getData rejects invalid payload and propagates authorization errors',
      () async {
    final invalid = StationsRepository(user,
        client: MockClient((_) async => http.Response('{}', 200)));
    await expectLater(
        invalid.loadDeviceData('001', '42'), throwsFormatException);
    final denied = StationsRepository(user,
        client: MockClient((_) async => http.Response('', 403)));
    await expectLater(denied.loadDeviceData('001', '42'),
        throwsA(isA<StationApiException>()));
  });
  test('expired token fails without demo fallback', () async {
    final repo = StationsRepository(user,
        client: MockClient((_) async => http.Response('', 401)));
    await expectLater(repo.load(), throwsA(isA<StationApiException>()));
  });
  test('missing token never sends a request', () async {
    final repo = StationsRepository(
        const AuthUser(
            id: '7',
            displayName: 'Test',
            accountType: MobileAccountType.stationTechnician),
        client: MockClient((_) async => throw StateError('Must not send')));
    await expectLater(repo.loadProfile(), throwsA(isA<StationApiException>()));
  });
}
