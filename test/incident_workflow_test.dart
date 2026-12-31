import 'dart:async';
import 'dart:convert';

import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/ami_tickets.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:afdd_alert_app/smartgrid/workflow.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const incidentId = 'e4e79751-6701-4f61-94d9-bda08a8a2658';
const user = AuthUser(
    id: '18',
    categoryId: '001001',
    displayName: 'AMI',
    accountType: MobileAccountType.ami,
    accessToken: 'jwt');

Map<String, dynamic> incidentJson({String stage = 'open', int version = 1}) => {
      'id': incidentId,
      'device': '99999999999999999999',
      'title': 'Mất dữ liệu',
      'time': '2026-12-29T01:00:00.000Z',
      'updatedAt': '2026-12-29T02:00:00.000Z',
      'detail': 'Kiểm tra modem',
      'stage': stage,
      'version': version,
      'assignee': stage == 'assigned' ? 'Đội khác' : null,
      'history': ['Legacy audit text'],
      'historyEvents': [
        {
          'actorId': '18',
          'action': 'Tạo phiếu',
          'note': 'Kiểm tra tại trạm',
          'createdAt': '2026-12-29T01:00:00.000Z'
        }
      ]
    };
http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Map<String, dynamic> permissionJson(
        {bool create = true, bool process = true}) =>
    {
      'permissions': {
        'canViewAlerts': true,
        'canViewIncidents': true,
        'canCreateIncident': create,
        'canProcessIncident': process
      }
    };

Future<void> mount(WidgetTester tester, StationsRepository repo,
    {ValueChanged<Incident>? changed}) async {
  tester.view.physicalSize = const Size(430, 1700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final initial = Incident.fromJson(incidentJson());
  final site = Site('001001', 'AMI', '', {Module.meter: {}}, [], [initial], {});
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: SingleChildScrollView(
              child: IncidentView(
                  site, initial, repo, (_) {}, changed ?? (_) {})))));
}

class ShellIncidentRepository extends StationsRepository {
  ShellIncidentRepository()
      : super(user, client: MockClient((request) async {
          if (request.url.path.endsWith('/permissions')) {
            return jsonResponse(permissionJson());
          }
          expect(request.url.path, '/api/mobile/v1/incidents/$incidentId');
          return jsonResponse({'incident': incidentJson()});
        }));

  @override
  Future<Map<String, dynamic>> loadProfile() async => {};
  @override
  Future<MobileIncidentPage> loadMobileIncidents(
          {String? status,
          String? meterId,
          int page = 1,
          int limit = 50}) async =>
      MobileIncidentPage(incidents: [], page: page, hasMore: false);
  @override
  Future<AmiQualityReport> loadAmiQualityReport({DateTime? at}) async =>
      const AmiQualityReport(groups: [], units: []);
  @override
  Future<List<AmiOperationalAlert>> loadAmiOperationalAlerts(
          {String? categoryId, String type = '-1', String? meterId}) async =>
      [
        AmiOperationalAlert(
            sourceAlertKey: 'a' * 64,
            meterId: '99999999999999999999',
            customerName: 'Khách hàng A',
            alertTime: '29/12/2026 08:00',
            latestAlertTime: '29/12/2026 09:00',
            alertType: 'Mất dữ liệu',
            description: 'Chưa có dữ liệu',
            sequence: '1',
            incident: Incident.fromJson(incidentJson()))
      ];
}

void main() {
  testWidgets('create-only permission never displays processing controls',
      (tester) async {
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson(create: true, process: false));
      }
      expect(request.method, 'GET');
      return jsonResponse({'incident': incidentJson()});
    }));
    await mount(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('incident-advance')), findsNothing);
    expect(find.byKey(const ValueKey('incident-note')), findsNothing);
    expect(
        find.textContaining('chưa được cấp quyền xử lý (49)'), findsOneWidget);
    expect(find.textContaining('Tài khoản 18'), findsOneWidget);
  });

  testWidgets(
      'a revoked processing grant is re-read after 403 without retrying the write',
      (tester) async {
    var process = true, writes = 0;
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson(process: process));
      }
      if (request.method == 'PATCH') {
        writes++;
        process = false;
        return jsonResponse(
            {'error': 'INCIDENT_PROCESS_PERMISSION_REQUIRED'}, 403);
      }
      return jsonResponse({'incident': incidentJson()});
    }));
    await mount(tester, repo);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('incident-advance')));
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(find.byKey(const ValueKey('incident-advance')), findsNothing);
    expect(
        find.textContaining(
            'Tài khoản chưa được cấp quyền Xử lý phiếu yêu cầu (49).'),
        findsOneWidget);
  });

  testWidgets(
      'linked incident outside the loaded list opens and updates the shell without a range error',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: GridShell(user: user, repository: ShellIncidentRepository())));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Chi tiết'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chi tiết'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mở phiếu xử lý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở phiếu xử lý'));
    await tester.pumpAndSettle();
    expect(find.byType(IncidentView), findsOneWidget);
    expect(find.textContaining('Tài khoản 18'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.byType(AmiTicketCard), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'detail must load before acting, even when the meter has no loaded asset',
      (tester) async {
    final detail = Completer<http.Response>();
    final requests = <http.Request>[];
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson());
      }
      requests.add(request);
      if (request.method == 'GET') return detail.future;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['expectedStage'], 'assigned');
      expect(body['expectedVersion'], 3);
      return jsonResponse(
          {'incident': incidentJson(stage: 'verified', version: 4)});
    }));
    await mount(tester, repo);
    expect(find.byKey(const ValueKey('incident-advance')), findsNothing);
    detail.complete(jsonResponse(
        {'incident': incidentJson(stage: 'assigned', version: 3)}));
    await tester.pumpAndSettle();
    expect(find.text('Xác minh kết quả'), findsOneWidget);
    expect(find.textContaining('Tài khoản 18'), findsOneWidget);
    expect(find.textContaining('Kiểm tra tại trạm'), findsOneWidget);
    expect(find.text('Legacy audit text'), findsNothing);
    await tester.enterText(
        find.byKey(const ValueKey('incident-note')), 'Đã xác minh');
    await tester.tap(find.byKey(const ValueKey('incident-advance')));
    await tester.pumpAndSettle();
    expect(find.text('Đóng phiếu'), findsOneWidget);
    expect(requests.map((r) => r.method), ['GET', 'PATCH']);
  });

  testWidgets(
      '409 reloads the exact incident, retains draft and never resubmits automatically',
      (tester) async {
    var gets = 0, patches = 0;
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson());
      }
      if (request.method == 'GET') {
        gets++;
        return jsonResponse({
          'incident': incidentJson(
              stage: gets == 1 ? 'accepted' : 'assigned',
              version: gets == 1 ? 2 : 3)
        });
      }
      patches++;
      if (patches == 1) {
        return jsonResponse({'error': 'INCIDENT_VERSION_CONFLICT'}, 409);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['expectedStage'], 'assigned');
      expect(body['expectedVersion'], 3);
      return jsonResponse(
          {'incident': incidentJson(stage: 'verified', version: 4)});
    }));
    await mount(tester, repo);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('incident-note')), 'Đội của tôi');
    await tester.tap(find.byKey(const ValueKey('incident-advance')));
    await tester.pumpAndSettle();
    expect(gets, 2);
    expect(patches, 1);
    expect(find.textContaining('Đã tải trạng thái mới'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('incident-note')))
            .controller!
            .text,
        'Đội của tôi');
    expect(find.text('Đội khác'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('incident-advance')));
    await tester.pumpAndSettle();
    expect(patches, 2);
    expect(find.text('Đóng phiếu'), findsOneWidget);
  });

  testWidgets(
      'failed detail never enables a stale transition, manual retry restores it',
      (tester) async {
    var gets = 0;
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson());
      }
      expect(request.method, 'GET');
      gets++;
      if (gets == 1) {
        return jsonResponse(
            {'error': 'MOBILE_STORAGE_NOT_READY', 'requestId': 'ref-503'}, 503);
      }
      return jsonResponse({'incident': incidentJson()});
    }));
    await mount(tester, repo);
    await tester.pumpAndSettle();
    expect(find.textContaining('Mã tra cứu: ref-503'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('incident-advance')))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const ValueKey('incident-reload')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('incident-advance')))
            .onPressed,
        isNotNull);
  });

  testWidgets(
      'uncertain write keeps draft and requires a successful read before retrying',
      (tester) async {
    var gets = 0, patches = 0;
    final repo = StationsRepository(user, client: MockClient((request) async {
      if (request.url.path.endsWith('/permissions')) {
        return jsonResponse(permissionJson());
      }
      if (request.method == 'GET') {
        gets++;
        return jsonResponse({'incident': incidentJson()});
      }
      patches++;
      throw TimeoutException('Network interrupted');
    }));
    await mount(tester, repo);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('incident-note')), 'Ghi chú chưa gửi');
    await tester.tap(find.byKey(const ValueKey('incident-advance')));
    await tester.pumpAndSettle();
    expect(patches, 1);
    expect(find.textContaining('Chưa xác nhận được kết quả cập nhật'),
        findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('incident-advance')))
            .onPressed,
        isNull);
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('incident-note')))
            .controller!
            .text,
        'Ghi chú chưa gửi');
    await tester.tap(find.byKey(const ValueKey('incident-reload')));
    await tester.pumpAndSettle();
    expect(gets, 2);
    expect(patches, 1);
  });
}
