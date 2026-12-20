import 'dart:convert';
import 'package:afdd_alert_app/smartgrid/api_repository.dart';
import 'package:afdd_alert_app/models/afdd_models.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const user = AuthUser(
      id: '1',
      displayName: 'Test',
      role: UserRole.manager,
      accessToken: 'sample');
  test('snapshot scopes devices and confirms event transitions', () async {
    final event = {
      'id': 'E1',
      'device': 'CT1',
      'title': 'Thiếu dữ liệu',
      'detail': 'I/O',
      'stage': 'open',
      'history': [],
      'urgent': false,
      'time': '09:42'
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
      expect(request.url.path, '/api/mobile/v1/events/advance');
      expect(jsonDecode(request.body)['expectedStage'], 'open');
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'event': {...event, 'stage': 'accepted'}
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
