import 'dart:convert';

import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/ami_dashboard.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const user = AuthUser(
    id: '18',
    categoryId: '001001',
    displayName: 'AMI',
    accountType: MobileAccountType.ami,
    accessToken: 'jwt');
Map<String, dynamic> capabilities({bool create = true, bool process = false}) =>
    {
      'permissions': {
        'canViewAlerts': true,
        'canViewIncidents': true,
        'canCreateIncident': create,
        'canProcessIncident': process
      }
    };
Map<String, dynamic> record() => {
      'id': 'e4e79751-6701-4f61-94d9-bda08a8a2658',
      'device': '101',
      'title': 'Yêu cầu từ Tổng quan',
      'time': '2026-12-29T01:00:00Z',
      'detail': 'Kiểm tra modem',
      'stage': 'open',
      'version': 1,
      'history': ['Đã tạo phiếu']
    };
http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

class PermissionShellRepository extends StationsRepository {
  bool create;
  bool failPermissions;
  PermissionShellRepository({this.create = false, this.failPermissions = false})
      : super(user);
  @override
  Future<Map<String, dynamic>> loadProfile() async => {};
  @override
  Future<MobileIncidentPermissions> loadMobileIncidentPermissions() async {
    if (failPermissions) throw const StationApiException(503);
    return MobileIncidentPermissions.fromJson(
        capabilities(create: create)['permissions'] as Map<String, dynamic>);
  }

  @override
  Future<MobileIncidentPage> loadMobileIncidents(
          {String? status,
          String? meterId,
          int page = 1,
          int limit = 50}) async =>
      MobileIncidentPage(incidents: [], page: page, hasMore: false);
  @override
  Future<AmiQualityReport> loadAmiQualityReport({DateTime? at}) async =>
      const AmiQualityReport(groups: [
        AmiQualityGroup(
            categoryId: '001001',
            name: 'STARLAKE',
            onlineCount: 0,
            successfulReads: 0,
            noDataCount: 1,
            totalPoints: 1,
            dataPercent: 0,
            onlinePercent: 0)
      ], units: []);
  @override
  Future<List<AmiMissingMeter>> loadAmiMissingData(
          String categoryId, DateTime at,
          {String cursor = 'cv_1'}) async =>
      [
        AmiMissingMeter.fromJson({
          'code': '001001',
          'socongto': '0002553000101',
          'tenkhachhang': 'Điểm thử',
          'codulieu': 0
        }, 0)
      ];
}

void main() {
  testWidgets(
      'Overview creation keeps the API-confirmed canonical ID and reopens the existing ticket',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var creates = 0;
    final repo = StationsRepository(user, client: MockClient((request) async {
      switch (request.url.path) {
        case '/api/mobile/v1/permissions':
          return jsonResponse(capabilities());
        case '/api/account/me':
          return jsonResponse({});
        case '/api/mobile/v1/incidents':
          if (request.method == 'POST') {
            creates++;
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['meterId'], '0002553000101');
            expect(body['meterIdentifierType'], 'meterNumber');
            return jsonResponse({'incident': record()}, 201);
          }
          return jsonResponse({'incidents': [], 'page': 1, 'hasMore': false});
        case '/api/thongkechatluong':
          return jsonResponse({
            'cv_1': [
              {
                'danhmucid': '001001',
                'tendanhmuc': 'STARLAKE',
                'tongonline': 0,
                'docthanhcong': 0,
                'chuacodulieu': 1,
                'tongdiemdo': 1,
                'tyle': 0,
                'tyleonline': 0
              }
            ],
            'cv_2': []
          });
        case '/api/thongkechatluong_getdiemdoloi':
          return jsonResponse([
            {
              'code': '001001',
              'socongto': '0002553000101',
              'tenkhachhang': 'Điểm thử',
              'codulieu': 0
            }
          ]);
        default:
          return jsonResponse({'incident': record()});
      }
    }));
    await tester
        .pumpWidget(MaterialApp(home: GridShell(user: user, repository: repo)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tạo phiếu yêu cầu xử lý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo phiếu yêu cầu xử lý'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Kiểm tra modem');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Tạo phiếu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo phiếu'));
    await tester.pumpAndSettle();
    expect(creates, 1);
    expect(find.text('Yêu cầu từ Tổng quan'), findsOneWidget);
    expect(
        repo.confirmedMeterId(MeterIdentifierType.meterNumber, '0002553000101'),
        '101');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Mở phiếu: Chờ xác minh'), findsOneWidget);
    await tester.ensureVisible(find.text('Mở phiếu: Chờ xác minh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở phiếu: Chờ xác minh'));
    await tester.pumpAndSettle();
    expect(creates, 1);
    expect(find.text('Yêu cầu từ Tổng quan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('capabilities require authenticated GET and strictly typed booleans',
      () async {
    var valid = true;
    final repo = StationsRepository(user, client: MockClient((request) async {
      expect(request.url.path, '/api/mobile/v1/permissions');
      expect(request.headers['authorization'], 'Bearer jwt');
      return jsonResponse(valid
          ? capabilities()
          : {
              'permissions': {'canCreateIncident': 'true'}
            });
    }));
    final access = await repo.loadMobileIncidentPermissions();
    expect(access.canCreateIncident, isTrue);
    expect(access.canProcessIncident, isFalse);
    valid = false;
    await expectLater(
        repo.loadMobileIncidentPermissions(), throwsA(isA<FormatException>()));
  });

  test(
      'Overview sends a typed serial and records only the canonical ID confirmed by the API',
      () async {
    const serial = '0002553000101';
    final repo = StationsRepository(user, client: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['meterId'], serial);
      expect(body['meterIdentifierType'], 'meterNumber');
      return jsonResponse({'incident': record()}, 201);
    }));
    expect(
        repo.confirmedMeterId(MeterIdentifierType.meterNumber, serial), isNull);
    final result = await repo.createMobileIncident(
        meterId: serial,
        meterIdentifierType: MeterIdentifierType.meterNumber,
        title: 'Yêu cầu',
        description: 'Kiểm tra');
    expect(result.device, '101');
    expect(
        repo.confirmedMeterId(MeterIdentifierType.meterNumber, serial), '101');
    expect(
        repo.confirmedMeterId(MeterIdentifierType.meterCode, serial), isNull);
  });

  test('a failed request never invents a canonical mapping', () async {
    final repo = StationsRepository(user,
        client: MockClient((_) async =>
            jsonResponse({'error': 'METER_IDENTIFIER_AMBIGUOUS'}, 409)));
    await expectLater(
        repo.createMobileIncident(
            meterId: '2553000101',
            meterIdentifierType: MeterIdentifierType.meterNumber,
            title: 'Yêu cầu',
            description: 'Kiểm tra'),
        throwsA(isA<StationApiException>()));
    expect(repo.confirmedMeterId(MeterIdentifierType.meterNumber, '2553000101'),
        isNull);
    expect(
        const StationApiException(409, code: 'METER_IDENTIFIER_AMBIGUOUS')
            .toString(),
        contains('trùng nhiều điểm đo'));
  });

  test(
      'missing data uses explicit serial/pole references and never a generated fallback for writes',
      () {
    final serial = AmiMeterPoint.fromMissingMeter(AmiMissingMeter.fromJson(
        {'code': '001001', 'socongto': '000123', 'codulieu': 0}, 0));
    expect(serial.identifierType, MeterIdentifierType.meterNumber);
    expect(serial.asset.id, '000123');
    final pole = AmiMeterPoint.fromMissingMeter(AmiMissingMeter.fromJson(
        {'code': '001001', 'macot': 'P-01', 'codulieu': 0}, 0));
    expect(pole.identifierType, MeterIdentifierType.meterCode);
    final canonical = AmiMeterPoint.fromMissingMeter(AmiMissingMeter.fromJson({
      'code': '001001',
      'meterid': '99999999999999999999',
      'socongto': '000123',
      'codulieu': 0
    }, 0));
    expect(canonical.identifierType, MeterIdentifierType.meterId);
    expect(canonical.asset.id, '99999999999999999999');
    final unknown = AmiMeterPoint.fromMissingMeter(
        AmiMissingMeter.fromJson({'code': '001001', 'codulieu': 0}, 0));
    expect(unknown.identifierType, isNull);
  });

  testWidgets('read-only users see missing data without create actions',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: GridShell(user: user, repository: PermissionShellRepository())));
    await tester.pumpAndSettle();
    expect(find.text('Điểm thử'), findsOneWidget);
    expect(find.text('Số công tơ: 0002553000101'), findsOneWidget);
    expect(find.text('Tạo phiếu yêu cầu xử lý'), findsNothing);
    expect(find.textContaining('chưa có quyền tạo phiếu'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'permission errors fail closed and retry can reveal the granted action',
      (tester) async {
    final repo = PermissionShellRepository(create: true, failPermissions: true);
    await tester
        .pumpWidget(MaterialApp(home: GridShell(user: user, repository: repo)));
    await tester.pumpAndSettle();
    expect(find.text('Tạo phiếu yêu cầu xử lý'), findsNothing);
    expect(find.textContaining('Không kiểm tra được quyền'), findsOneWidget);
    repo.failPermissions = false;
    await tester.ensureVisible(find.text('Kiểm tra lại quyền'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra lại quyền'));
    await tester.pumpAndSettle();
    expect(find.text('Tạo phiếu yêu cầu xử lý'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
