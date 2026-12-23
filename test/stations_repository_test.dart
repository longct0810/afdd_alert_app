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
    expect(site.alertCount, 1);
    expect(site.assets.single.readings, isEmpty);
    expect(site.access.values.single, isEmpty);
    expect(paths.toSet(),
        {'/api/account/me', '/api/stations', '/api/stations/overview'});
  });
  test('stale overview does not report a known alarm count', () async {
    final repo = StationsRepository(user, client: MockClient((request) async {
      final body = request.url.path.endsWith('/stations/overview')
          ? {
              'staleAfterSeconds': 1,
              'stations': [
                {
                  'code': '001',
                  'state': 'fresh',
                  'lastSeen': DateTime.now()
                      .subtract(const Duration(minutes: 1))
                      .millisecondsSinceEpoch,
                  'alarms': ['Relay trip']
                }
              ]
            }
          : {
              'stations': [
                {
                  'code': '001',
                  'name': 'Trạm Hà',
                  'groupName': 'Nhóm 1',
                  'devices': []
                }
              ]
            };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));

    final site = (await repo.load()).single;
    expect(site.alertCount, isNull);
    expect(site.reports['Cảnh báo'], 'Chưa đủ dữ liệu để đánh giá');
  });
  test('missing alarm data is not presented as zero alerts', () async {
    final repo = StationsRepository(user, client: MockClient((request) async {
      final body = request.url.path.endsWith('/stations/overview')
          ? {
              'stations': [
                {'code': '001', 'state': 'fresh'}
              ]
            }
          : {
              'stations': [
                {
                  'code': '001',
                  'name': 'Trạm Hà',
                  'groupName': 'Nhóm 1',
                  'devices': []
                }
              ]
            };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));

    final site = (await repo.load()).single;
    expect(site.alertCount, isNull);
    expect(site.reports['Cảnh báo'], 'Chưa đủ dữ liệu để đánh giá');
  });
  test('only the owning station can use the RMU in a mixed directory',
      () async {
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/getData')) {
        return http.Response(
            jsonEncode([
              ['Ia', 88, 3408, 17, ''],
              ['Ia', 99, 3408, 55, ''],
              ['UA', 42, 5000, 230, '']
            ]),
            200);
      }
      return http.Response(
          jsonEncode({
            'stations': [
              for (final code in ['001', '002'])
                {
                  'code': code,
                  'name': code,
                  'devices': [
                    {
                      'code': '001',
                      'id_thietbi': '42',
                      'name': 'MBA',
                      'loaithietbi': 'MBA'
                    },
                    {
                      'code': '002',
                      'id_thietbi': '88',
                      'name': 'RMU',
                      'loaithietbi': 'RMU'
                    },
                  ]
                }
            ]
          }),
          200);
    }));
    final sites = await repo.load();
    expect(sites.first.assets.single.id, '42');
    expect(sites.last.assets.single.id, '88');
    final first =
        await repo.loadDeviceData(sites.first.id, sites.first.assets.single.id);
    final second =
        await repo.loadDeviceData(sites.last.id, sites.last.assets.single.id);
    expect(first.single.ioa, '5000');
    expect(second.single.value, '17');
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
            ['Ia', 88, 3408, 12.34, '', 0.01],
            ['RMU', 99, 3408, 999, '', 1],
            ['RMU', 88, 100, 999, '', 1],
            ['invalid'],
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    final rows = await repo.loadDeviceData('001', '42');
    final combined = await repo.loadSnapshot('001', '42', rmuId: '88');
    expect(combined.map((r) => r.value), ['22.5', '—', '12.34']);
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

  test('dashboard history sends the selected IOAs and parses matching samples',
      () async {
    final repository =
        StationsRepository(user, client: MockClient((request) async {
      expect(request.url.path, '/api/dashboard_thongkesolieu');
      expect(request.method, 'POST');
      expect(request.headers['authorization'], 'Bearer jwt');
      expect(jsonDecode(request.body), {
        'v_idthietbi': '42',
        'v_tungay': '04/11/2026',
        'v_denngay': '05/11/2026',
        'v_ioa': '5073,5074',
      });
      return http.Response(
        jsonEncode([
          {
            'json_data': jsonEncode({
              'cambien': [
                {
                  'id_thietbi': '42',
                  'ioa_diachi': 5073,
                  'ioa_ten': 'Pa',
                  'time': '04/11/2026 10:00:00',
                  'value': 0,
                  'ghichu': 'kW',
                },
                {
                  'id_thietbi': '99',
                  'ioa_diachi': 5074,
                  'time': '04/11/2026 10:00:00',
                  'value': 4,
                },
              ],
            }),
          },
        ]),
        200,
      );
    }));

    final points = await repository.loadDashboardHistory(
      '42',
      DateTime(2026, 11, 4),
      DateTime(2026, 11, 5),
      series: const {5073: 'Pha A', 5074: 'Pha B'},
      unit: 'kW',
    );

    expect(points, hasLength(1));
    expect(points.single.ioa, 5073);
    expect(points.single.label, 'Pa');
    expect(points.single.unit, 'kW');
    expect(points.single.value, 0);
    expect(points.single.time, DateTime.utc(2026, 11, 4, 3));
  });
}
