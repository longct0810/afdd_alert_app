import 'dart:convert';
import 'package:afdd_alert_app/smartgrid/api_repository.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const user = AuthUser(
      id: '1',
      displayName: 'Test',
      accountType: MobileAccountType.stationTechnician,
      accessToken: 'sample');
  test('snapshot scopes devices and confirms event transitions', () async {
    final event = {
      'id': 'e4e79751-6701-4f61-94d9-bda08a8a2658',
      'device': 'CT1',
      'title': 'Thiếu dữ liệu',
      'detail': 'I/O',
      'stage': 'open',
      'history': [],
      'urgent': false,
      'time': '09:42',
      'assignee': null,
      'version': 1,
      'sourceAlertKey': null
    };
    final client = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer sample');
      if (request.method == 'GET') {
        expect(request.url.path, '/api/mobile/v1/snapshot');
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'sites': [
                {
                  'id': '01',
                  'title': 'Trạm',
                  'updated': '09:45',
                  'access': {
                    'meter': ['acknowledge']
                  },
                  'assets': [
                    {
                      'module': 'meter',
                      'id': 'CT1',
                      'name': 'Tổng',
                      'source': 'HES',
                      'status': 'Đủ',
                      'readings': {},
                      'series': []
                    },
                    {'module': 'station'}
                  ],
                  'events': [event],
                  'reports': {}
                }
              ]
            })),
            200);
      }
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/mobile/v1/incidents/${event['id']}');
      expect(jsonDecode(request.body)['expectedStage'], 'open');
      expect(jsonDecode(request.body)['expectedVersion'], 1);
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'incident': {...event, 'stage': 'accepted', 'version': 2}
          })),
          200);
    });
    final repo = ApiGridRepository(user, client: client);
    final site = (await repo.load()).single;
    expect(site.assets.single.name, 'Tổng');
    final next = await repo.advance(site.id, site.events.single, 'Tiếp nhận');
    expect(next.stage.name, 'accepted');
  });
  test('API never falls back to demo on auth failure', () async {
    final repo = ApiGridRepository(user,
        client: MockClient((_) async => http.Response('', 403)));
    await expectLater(repo.load(), throwsA(isA<http.ClientException>()));
  });
}
