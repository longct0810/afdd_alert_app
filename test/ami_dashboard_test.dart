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
    await tester.tap(createButton);
    expect(created?.asset.id, '123456782');
    expect(created?.hasTodayData, isFalse);
  });

  testWidgets('live AMI shell requests quality APIs without station endpoints',
      (tester) async {
    final paths = <String>[];
    final repository = StationsRepository(user, client: MockClient((request) {
      paths.add(request.url.path);
      final response = switch (request.url.path) {
        '/api/account/me' => {'displayName': 'AMI'},
        '/api/thongkechatluong' => {
            'rows1': [
              {
                'danhmucid': '001001002001003',
                'tendanhmuc': 'CHỢ LONG BIÊN',
                'tongonline': 1,
                'docthanhcong': 9,
                'chuacodulieu': 1,
                'tongdiemdo': 10,
                'tyle': 90,
                'tyleonline': 10,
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
        _ => throw StateError('Unexpected endpoint: ${request.url.path}'),
      };
      return Future.value(
          http.Response.bytes(utf8.encode(jsonEncode(response)), 200));
    }));

    await tester.pumpWidget(
        MaterialApp(home: GridShell(user: user, repository: repository)));
    await tester.pumpAndSettle();

    expect(find.text('No data meter'), findsOneWidget);
    expect(paths.toSet(), {
      '/api/account/me',
      '/api/thongkechatluong',
      '/api/thongkechatluong_getdiemdoloi'
    });
    await tester.pumpWidget(const SizedBox());
  });
}
