import 'dart:convert';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const user = AuthUser(
      id: '7',
      displayName: 'Operator',
      accountType: MobileAccountType.stationTechnician,
      accessToken: 'jwt');
  test('AMI accounts are scoped to the metering module', () async {
    const amiUser = AuthUser(
        id: 'ami',
        displayName: 'AMI',
        accountType: MobileAccountType.ami,
        accessToken: 'jwt');
    final repo =
        StationsRepository(amiUser, client: MockClient((request) async {
      final station = {
        'code': '001',
        'name': 'Đơn vị AMI',
        'devices': [
          {'id_thietbi': '42', 'name': 'Công tơ 42', 'loaithietbi': 'AMI'}
        ]
      };
      return http.Response.bytes(
          utf8.encode(jsonEncode(request.url.path.endsWith('/overview')
              ? {
                  'stations': [
                    {
                      'code': '001',
                      'state': 'fresh',
                      'lastSeen': DateTime.now().millisecondsSinceEpoch
                    }
                  ]
                }
              : {
                  'stations': [station]
                })),
          200);
    }));

    final site = (await repo.load()).single;
    expect(site.devices(Module.meter).single.name, 'Công tơ 42');
    expect(site.devices(Module.station), isEmpty);
    expect(site.access[Module.meter],
        {Grant.acknowledge, Grant.assign, Grant.resolve});
  });
  test('AMI quality calls use the login category and parse both cursors',
      () async {
    const amiUser = AuthUser(
        id: '1',
        categoryId: '001001002001',
        displayName: 'AMI',
        accountType: MobileAccountType.ami,
        accessToken: 'jwt');
    final requests = <http.Request>[];
    final repo =
        StationsRepository(amiUser, client: MockClient((request) async {
      requests.add(request);
      expect(request.method, 'POST');
      expect(request.headers['authorization'], 'Bearer jwt');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (request.url.path == '/api/thongkechatluong') {
        expect(body, {
          'v_danhmucid': '001001002001',
          'v_ngay': '24/12/2026',
          'v_starttime': '00:00',
          'v_currenttime': '09:23',
          'v_mataikhoan': 1,
        });
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'cv_1': [
                {
                  'danhmucid': '001001002001003',
                  'tendanhmuc': 'CHỢ LONG BIÊN',
                  'tongonline': '10',
                  'docthanhcong': '593',
                  'chuacodulieu': '9',
                  'tongdiemdo': '602',
                  'tyle': '98.50',
                  'tyleonline': '1.66',
                }
              ],
              'cv_2': [
                {
                  'danhmucid': '001001002001',
                  'tendanhmuc': 'ĐIỆN LỰC TỪ LIÊM',
                  'tongonline': '10',
                  'chuacodulieu': '9',
                  'docthanhcong': '600',
                  'tongdiemdo': '609',
                  'tyleonline': '1.64',
                  'tyledocthanhcong': '98.52',
                }
              ]
            })),
            200);
      }

      expect(request.url.path, '/api/thongkechatluong_getdiemdoloi');
      expect(body, {
        'v_danhmucid': '001001002001003',
        'v_ngay': '24/12/2026',
        'v_starttime': '00:00',
        'v_currenttime': '09:23',
        'v_mataikhoan': 1,
        'v_phanbiet': 'cv_1',
      });
      return http.Response.bytes(
          utf8.encode(jsonEncode([
            {
              'code': '001001002001003',
              'tenkhachhang': 'C test',
              'socongto': '123456782',
              'macot': null,
              'codulieu': 0,
              'ketnoi': '4',
              'tendanhmuc': 'CHỢ LONG BIÊN',
            },
            {
              'code': '001001002001003',
              'tenkhachhang': 'Đã có dữ liệu',
              'socongto': '123456783',
              'codulieu': 1,
              'ketnoi': null,
            }
          ])),
          200);
    }));

    final report =
        await repo.loadAmiQualityReport(at: DateTime(2026, 12, 24, 9, 23));
    expect(report.groups.single.name, 'CHỢ LONG BIÊN');
    expect(report.groups.single.successfulReads, 593);
    expect(report.groups.single.dataPercent, 98.5);
    expect(report.units.single.onlinePercent, 1.64);

    final missing = await repo.loadAmiMissingData(
        report.groups.single.categoryId, DateTime(2026, 12, 24, 9, 23));
    expect(missing, hasLength(1));
    expect(missing.single.id, '123456782');
    expect(missing.single.customerName, 'C test');
    expect(missing.single.connectionCode, '4');
    expect(requests, hasLength(2));
  });
  test('AMI stats do not send requests without the account category', () async {
    final repo = StationsRepository(
        const AuthUser(
            id: '1',
            displayName: 'AMI',
            accountType: MobileAccountType.ami,
            accessToken: 'jwt'),
        client:
            MockClient((_) async => throw StateError('Unexpected request')));
    await expectLater(repo.loadAmiQualityReport(), throwsFormatException);
  });
  test('AMI parser accepts backend rows1 and rows2 cursor response', () async {
    const amiUser = AuthUser(
        id: '1',
        categoryId: '001001002001',
        displayName: 'AMI',
        accountType: MobileAccountType.ami,
        accessToken: 'jwt');
    final repo = StationsRepository(amiUser, client: MockClient((request) {
      final response = request.url.path.endsWith('getdiemdoloi')
          ? {'rows1': <dynamic>[]}
          : {
              'rows1': [
                {
                  'danhmucid': '001001002001003',
                  'tendanhmuc': 'CHỢ LONG BIÊN',
                  'tongonline': 10,
                  'docthanhcong': 593,
                  'chuacodulieu': 9,
                  'tongdiemdo': 602,
                  'tyle': 98.5,
                  'tyleonline': 1.66,
                }
              ],
              'rows2': [
                {
                  'danhmucid': '001001002001',
                  'tendanhmuc': 'ĐIỆN LỰC TỪ LIÊM',
                  'tongonline': 10,
                  'docthanhcong': 600,
                  'chuacodulieu': 9,
                  'tongdiemdo': 609,
                  'tyledocthanhcong': 98.52,
                  'tyleonline': 1.64,
                }
              ]
            };
      return Future.value(
          http.Response.bytes(utf8.encode(jsonEncode(response)), 200));
    }));

    final report = await repo.loadAmiQualityReport();
    expect(report.groups.single.categoryId, '001001002001003');
    expect(report.units.single.name, 'ĐIỆN LỰC TỪ LIÊM');
    expect(
        await repo.loadAmiMissingData(
            report.groups.single.categoryId, DateTime(2026, 12, 24)),
        isEmpty);
  });
  test('AMI operational alerts use the mobile API and parse tracked alert rows',
      () async {
    const amiUser = AuthUser(
        id: '1',
        categoryId: '001001002001003',
        displayName: 'AMI',
        accountType: MobileAccountType.ami,
        accessToken: 'jwt');
    final repo = StationsRepository(amiUser, client: MockClient((request) {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/mobile/v1/alerts');
      expect(request.url.queryParameters, {'type': '-1'});
      expect(request.headers['authorization'], 'Bearer jwt');
      return Future.value(http.Response.bytes(
          utf8.encode(jsonEncode({
            'alerts': [
              {
                'sourceAlertKey': List.filled(64, 'a').join(),
                'meterId': '123456782',
                'customerName': 'C test',
                'alertTime': '24/12/2026 08:15',
                'latestAlertTime': '24/12/2026 09:23',
                'alertType': 'Mất dữ liệu',
                'description': 'Chưa nhận dữ liệu trong ngày',
                'sequence': '1',
                'incident': null,
              }
            ]
          })),
          200));
    }));

    final alerts = await repo.loadAmiOperationalAlerts();
    expect(alerts, hasLength(1));
    expect(alerts.single.meterId, '123456782');
    expect(alerts.single.customerName, 'C test');
    expect(alerts.single.alertType, 'Mất dữ liệu');
    expect(alerts.single.description, 'Chưa nhận dữ liệu trong ngày');
    expect(alerts.single.sourceAlertKey, List.filled(64, 'a').join());
  });
  test(
      'mobile incident creation accepts 201 and incident listing parses history',
      () async {
    final requests = <http.Request>[];
    final repo = StationsRepository(
        const AuthUser(
            id: '1',
            categoryId: '001001002001003',
            displayName: 'AMI',
            accountType: MobileAccountType.ami,
            accessToken: 'jwt'), client: MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'created': true,
              'incident': {
                'id': 'e4e79751-6701-4f61-94d9-bda08a8a2658',
                'device': '123456782',
                'title': 'Mất dữ liệu',
                'time': '2026-12-29T02:23:00.000Z',
                'detail': 'Kiểm tra modem',
                'stage': 'open',
                'assignee': null,
                'version': 1,
                'sourceAlertKey': null,
                'history': ['Đã tạo phiếu']
              }
            })),
            201);
      }
      expect(request.url.path, '/api/mobile/v1/incidents');
      expect(request.url.queryParameters,
          {'page': '2', 'limit': '10', 'status': 'open'});
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'incidents': [
              {
                'id': 'e4e79751-6701-4f61-94d9-bda08a8a2658',
                'device': '123456782',
                'title': 'Mất dữ liệu',
                'time': '2026-12-29T02:23:00.000Z',
                'detail': 'Kiểm tra modem',
                'stage': 'open',
                'assignee': null,
                'version': 1,
                'sourceAlertKey': null,
                'history': ['Đã tạo phiếu']
              }
            ],
            'page': 2,
            'hasMore': true
          })),
          200);
    }));

    final created = await repo.createMobileIncident(
        meterId: '123456782',
        title: 'Mất dữ liệu',
        description: 'Kiểm tra modem');
    final listed =
        await repo.loadMobileIncidents(status: 'open', page: 2, limit: 10);
    expect(created.id, 'e4e79751-6701-4f61-94d9-bda08a8a2658');
    expect(listed.incidents.single.stage, Stage.open);
    expect(listed.incidents.single.history, ['Đã tạo phiếu']);
    expect(listed.page, 2);
    expect(listed.hasMore, isTrue);
    expect(requests.map((request) => request.method), ['POST', 'GET']);
    expect(requests.first.headers['authorization'], 'Bearer jwt');
  });

  test('detail uses exact ID and parses structured history and updated time',
      () async {
    const id = 'e4e79751-6701-4f61-94d9-bda08a8a2658';
    final repo = StationsRepository(user, client: MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, startsWith('/api/mobile/v1/incidents/'));
      expect(request.headers['authorization'], 'Bearer jwt');
      return http.Response(
          jsonEncode({
            'incident': {
              'id': id,
              'device': '99999999999999999999',
              'title': 'Test',
              'time': '2026-12-29T01:00:00Z',
              'detail': 'Test',
              'stage': 'assigned',
              'version': 3,
              'history': ['Legacy'],
              'updatedAt': '2026-12-29T02:00:00Z',
              'historyEvents': [
                {
                  'actorId': '18',
                  'action': 'Assigned',
                  'note': 'Team 1',
                  'createdAt': '2026-12-29T02:00:00Z'
                }
              ]
            }
          }),
          200);
    }));
    final result = await repo.loadMobileIncident(id);
    expect(result.historyEvents.single.actorId, '18');
    expect(result.historyEvents.single.note, 'Team 1');
    expect(result.updatedAt, DateTime.utc(2026, 12, 29, 2));
    expect(result.device, '99999999999999999999');
    await expectLater(
        repo.loadMobileIncident('another-id'), throwsA(isA<FormatException>()));
  });

  test('alert filter preserves meter IDs larger than a JavaScript integer',
      () async {
    const ami = AuthUser(
        id: '1',
        categoryId: '001',
        displayName: 'AMI',
        accountType: MobileAccountType.ami,
        accessToken: 'jwt');
    final repo = StationsRepository(ami, client: MockClient((request) async {
      expect(request.url.queryParameters['meterId'], '99999999999999999999');
      return http.Response('{"alerts":[]}', 200);
    }));
    expect(await repo.loadAmiOperationalAlerts(meterId: '99999999999999999999'),
        isEmpty);
  });

  test('API errors expose safe codes and request IDs, never raw server text',
      () async {
    final repo = StationsRepository(user,
        client: MockClient((request) async => http.Response(
            jsonEncode({
              'error': 'METER_NOT_IN_ACCOUNT_SCOPE',
              'requestId': 'ref-123',
              'message': 'internal SQL secret'
            }),
            404)));
    try {
      await repo.loadMobileIncident('some-id');
      fail('Expected a typed API error');
    } on StationApiException catch (error) {
      expect(error.status, 404);
      expect(error.code, 'METER_NOT_IN_ACCOUNT_SCOPE');
      expect(error.toString(), contains('phạm vi tài khoản'));
      expect(error.toString(), contains('ref-123'));
      expect(error.toString(), isNot(contains('internal SQL secret')));
    }
  });

  test('mobile incident listing rejects missing pagination metadata', () async {
    final repository = StationsRepository(user,
        client: MockClient((_) async => http.Response.bytes(
            utf8.encode(jsonEncode({'incidents': []})), 200)));

    await expectLater(
        repository.loadMobileIncidents(), throwsA(isA<FormatException>()));
  });

  test('mobile incident transitions send expected version and assignee',
      () async {
    final repo = StationsRepository(
        const AuthUser(
            id: '1',
            categoryId: '001001002001003',
            displayName: 'AMI',
            accountType: MobileAccountType.ami,
            accessToken: 'jwt'), client: MockClient((request) async {
      expect(request.method, 'PATCH');
      expect(request.url.path,
          '/api/mobile/v1/incidents/e4e79751-6701-4f61-94d9-bda08a8a2658');
      expect(jsonDecode(request.body), {
        'expectedStage': 'accepted',
        'expectedVersion': 2,
        'note': 'Giao việc Đội hiện trường 1',
        'assignee': 'Đội hiện trường 1'
      });
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'incident': {
              'id': 'e4e79751-6701-4f61-94d9-bda08a8a2658',
              'device': '123456782',
              'title': 'Mất dữ liệu',
              'time': '2026-12-29T02:23:00.000Z',
              'detail': 'Kiểm tra modem',
              'stage': 'assigned',
              'assignee': 'Đội hiện trường 1',
              'version': 3,
              'sourceAlertKey': null,
              'history': ['Đã tạo phiếu', 'Giao việc']
            }
          })),
          200);
    }));
    const current = Incident(
        'e4e79751-6701-4f61-94d9-bda08a8a2658',
        '123456782',
        'Mất dữ liệu',
        '2026-12-29T02:23:00.000Z',
        'Kiểm tra modem',
        stage: Stage.accepted,
        version: 2);
    final updated = await repo.advance(
        '001001002001003', current, 'Giao việc Đội hiện trường 1',
        assignee: 'Đội hiện trường 1');
    expect(updated.stage, Stage.assigned);
    expect(updated.version, 3);
    expect(updated.assignee, 'Đội hiện trường 1');
  });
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
