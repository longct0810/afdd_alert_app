import 'dart:async';
import 'dart:convert';

import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/ami_dashboard.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class DelayedAmiRepository extends StationsRepository {
  DelayedAmiRepository(super.user);
  Completer<AmiQualityReport>? nextReport;

  AmiQualityReport createReport(int percent) {
    final group = AmiQualityGroup(
        categoryId: '001001002001001',
        name: 'STARLAKE',
        onlineCount: 1,
        successfulReads: percent,
        noDataCount: 10 - percent,
        totalPoints: 10,
        dataPercent: percent.toDouble(),
        onlinePercent: 10);
    final unit = AmiQualityGroup(
        categoryId: '001001002001',
        name: 'ĐIỆN LỰC',
        onlineCount: 1,
        successfulReads: percent,
        noDataCount: 10 - percent,
        totalPoints: 10,
        dataPercent: percent.toDouble(),
        onlinePercent: 10);
    return AmiQualityReport(groups: [group], units: [unit]);
  }

  @override
  Future<AmiQualityReport> loadAmiQualityReport({DateTime? at}) =>
      nextReport?.future ?? Future.value(createReport(90));

  @override
  Future<List<AmiMissingMeter>> loadAmiMissingData(
          String categoryId, DateTime at,
          {String cursor = 'cv_1'}) async =>
      [];
}

void main() {
  const user = AuthUser(
      id: '1',
      categoryId: '001001002001',
      displayName: 'AMI',
      accountType: MobileAccountType.ami,
      accessToken: 'jwt');

  testWidgets('AMI dashboard renders API ratios and missing meters',
      (tester) async {
    final repository = StationsRepository(user, client: MockClient((request) {
      final response = request.url.path == '/api/thongkechatluong'
          ? {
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
            }
          : [
              {
                'code': '001001002001003',
                'tenkhachhang': 'C test',
                'socongto': '123456782',
                'macot': null,
                'codulieu': 0,
                'ketnoi': '4',
                'tendanhmuc': 'CHỢ LONG BIÊN',
              }
            ];
      return Future.value(
          http.Response.bytes(utf8.encode(jsonEncode(response)), 200));
    }));
    AmiMeterPoint? created;

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiOverview(
                    canCreateTicket: true,
                    site: const Site('001001002001', 'ĐIỆN LỰC TỪ LIÊM', '',
                        {Module.meter: <Grant>{}}, [], [], {}),
                    repository: repository,
                    createTicket: (point) => created = point)))));
    await tester.pumpAndSettle();

    expect(find.text('Tỉ lệ có dữ liệu: 98,52%'), findsOneWidget);
    expect(find.text('Tỉ lệ kết nối: 1,64%'), findsOneWidget);
    expect(find.text('C test'), findsOneWidget);
    expect(find.text('Mã kết nối: 4'), findsOneWidget);

    final createButton =
        find.widgetWithText(FilledButton, 'Tạo phiếu yêu cầu xử lý');
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    expect(created?.asset.id, '123456782');
    expect(created?.hasTodayData, isFalse);
  });

  testWidgets('live AMI shell requests quality and alert APIs', (tester) async {
    final paths = <String>[];
    final repository = StationsRepository(user, client: MockClient((request) {
      paths.add(request.url.path);
      final response = switch (request.url.path) {
        '/api/mobile/v1/permissions' => {
            'permissions': {
              'canViewAlerts': true,
              'canViewIncidents': true,
              'canCreateIncident': true,
              'canProcessIncident': true
            }
          },
        '/api/account/me' => {'displayName': 'AMI'},
        '/api/mobile/v1/incidents' => {
            'incidents': [],
            'page': 1,
            'hasMore': false
          },
        '/api/thongkechatluong' => {
            'rows1': [
              {
                'danhmucid': '001001002001001',
                'tendanhmuc': 'STARLAKE',
                'tongonline': 0,
                'docthanhcong': 7,
                'chuacodulieu': 0,
                'tongdiemdo': 7,
                'tyle': 100,
                'tyleonline': 0,
              },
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
                'tongonline': 1,
                'docthanhcong': 9,
                'chuacodulieu': 1,
                'tongdiemdo': 10,
                'tyledocthanhcong': 90,
                'tyleonline': 10,
              }
            ]
          },
        '/api/thongkechatluong_getdiemdoloi' => {
            'rows1': [
              {
                'code': '001001002001003',
                'tenkhachhang': 'No data meter',
                'socongto': '100001',
                'codulieu': 0,
                'ketnoi': null,
              }
            ]
          },
        '/api/mobile/v1/alerts' => {
            'alerts': [
              {
                'sourceAlertKey': List.filled(64, 'b').join(),
                'meterId': '100001',
                'customerName': 'No data meter',
                'alertTime': '08:15',
                'latestAlertTime': '09:23',
                'alertType': 'Mất dữ liệu',
                'description': 'Chưa nhận dữ liệu trong ngày',
                'sequence': '1',
                'incident': null,
              }
            ]
          },
        _ => throw StateError('Unexpected endpoint: ${request.url.path}'),
      };
      return Future.value(
          http.Response.bytes(utf8.encode(jsonEncode(response)), 200));
    }));

    await tester.pumpWidget(
        MaterialApp(home: GridShell(user: user, repository: repository)));
    await tester.pumpAndSettle();

    expect(find.text('No data meter'), findsOneWidget);
    expect(find.byKey(const ValueKey('ami-data-ratio-001001002001001')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('ami-no-data-ratio-001001002001001')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('ami-data-ratio-001001002001003')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('ami-no-data-ratio-001001002001003')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('ami-online-ratio-001001002001001')),
        findsNothing);
    final starlakeDataBar = find.descendant(
        of: find.byKey(const ValueKey('ami-data-ratio-001001002001001')),
        matching: find.byType(LinearProgressIndicator));
    final longBienDataBar = find.descendant(
        of: find.byKey(const ValueKey('ami-data-ratio-001001002001003')),
        matching: find.byType(LinearProgressIndicator));
    expect(tester.widget<LinearProgressIndicator>(starlakeDataBar).value, 1);
    expect(tester.widget<LinearProgressIndicator>(longBienDataBar).value, .985);
    expect(paths.toSet(), {
      '/api/account/me',
      '/api/mobile/v1/permissions',
      '/api/mobile/v1/incidents',
      '/api/thongkechatluong',
      '/api/thongkechatluong_getdiemdoloi',
    });
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    expect(find.text('Cảnh báo vận hành'), findsOneWidget);
    expect(find.text('Chưa nhận dữ liệu trong ngày'), findsOneWidget);
    expect(paths.last, '/api/mobile/v1/alerts');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('AMI ticket list fetches subsequent API pages', (tester) async {
    final requestedPages = <String>[];
    final repository = StationsRepository(user, client: MockClient((request) {
      if (request.url.path == '/api/mobile/v1/permissions') {
        return Future.value(http.Response(
            jsonEncode({
              'permissions': {
                'canViewAlerts': true,
                'canViewIncidents': true,
                'canCreateIncident': true,
                'canProcessIncident': true
              }
            }),
            200));
      }
      if (request.url.path == '/api/mobile/v1/incidents') {
        final page = request.url.queryParameters['page']!;
        requestedPages.add(page);
        final number = int.parse(page);
        final incident = {
          'id': number == 1
              ? 'e4e79751-6701-4f61-94d9-bda08a8a2658'
              : 'b3e44963-0813-423e-8e4a-030fe6a13aac',
          'device': '123456782',
          'title': 'Phiếu trang $number',
          'time': '2026-12-29T02:23:00.000Z',
          'detail': 'Kiểm tra modem',
          'stage': 'open',
          'assignee': null,
          'version': 1,
          'sourceAlertKey': null,
          'history': ['Đã tạo phiếu']
        };
        return Future.value(http.Response.bytes(
            utf8.encode(jsonEncode({
              'incidents': [incident],
              'page': number,
              'hasMore': number == 1
            })),
            200));
      }
      if (request.url.path == '/api/thongkechatluong') {
        return Future.value(http.Response.bytes(
            utf8.encode(jsonEncode({'cv_1': [], 'cv_2': []})), 200));
      }
      if (request.url.path == '/api/account/me') {
        return Future.value(http.Response.bytes(
            utf8.encode(jsonEncode({'displayName': 'AMI'})), 200));
      }
      throw StateError('Unexpected endpoint: ${request.url.path}');
    }));

    await tester.pumpWidget(
        MaterialApp(home: GridShell(user: user, repository: repository)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.text('Phiếu trang 1'), findsOneWidget);
    expect(find.text('Tải thêm phiếu'), findsOneWidget);

    await tester.tap(find.text('Tải thêm phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Phiếu trang 2'), findsOneWidget);
    expect(requestedPages, ['1', '2']);
  });

  testWidgets('AMI refresh keeps the previous dashboard visible while loading',
      (tester) async {
    final repository = DelayedAmiRepository(user);

    Widget dashboard(int revision) => MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiOverview(
                    canCreateTicket: true,
                    site: const Site('001001002001', 'ĐIỆN LỰC', '',
                        {Module.meter: <Grant>{}}, [], [], {}),
                    repository: repository,
                    dataRevision: revision,
                    createTicket: (_) {}))));

    await tester.pumpWidget(dashboard(0));
    await tester.pumpAndSettle();
    expect(find.text('Tỉ lệ có dữ liệu: 90,00%'), findsOneWidget);

    repository.nextReport = Completer<AmiQualityReport>();
    await tester.pumpWidget(dashboard(1));
    await tester.pump();

    expect(find.text('Tỉ lệ có dữ liệu: 90,00%'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsWidgets);

    repository.nextReport!.complete(repository.createReport(80));
    await tester.pumpAndSettle();
    expect(find.text('Tỉ lệ có dữ liệu: 80,00%'), findsOneWidget);

    repository.nextReport = Completer<AmiQualityReport>();
    await tester.pumpWidget(dashboard(2));
    await tester.pump();
    expect(find.text('Tỉ lệ có dữ liệu: 80,00%'), findsOneWidget);
    repository.nextReport!.completeError(Exception('Network unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Tỉ lệ có dữ liệu: 80,00%'), findsOneWidget);
    expect(
        find.textContaining('Đang hiển thị dữ liệu trước đó'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
