import 'dart:convert';

import 'package:afdd_alert_app/smartgrid/metric_history_charts.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const powerSeries = [
    DashboardMetricSeries(5073, 'Pha A'),
    DashboardMetricSeries(5074, 'Pha B'),
  ];

  test('power history averages each minute and interpolates short gaps', () {
    final start = DateTime.utc(2026, 11, 4, 3);
    final buckets = groupDashboardHistory(
      [
        _point(5073, start, 0),
        _point(5073, start.add(const Duration(seconds: 30)), 10),
        _point(5074, start.add(const Duration(minutes: 1)), 4),
        _point(5073, start.add(const Duration(minutes: 2)), 20),
      ],
      powerSeries,
      energy: false,
    );

    expect(buckets, hasLength(3));
    expect(buckets[0].values[5073], 5);
    expect(buckets[1].values[5074], 4);
    expect(buckets[1].values[5073], closeTo(16.6667, 0.001));
    expect(buckets[2].values[5073], 20);
  });

  test(
      'energy history keeps the last sample in each minute without filling gaps',
      () {
    final start = DateTime.utc(2026, 11, 4, 3);
    final buckets = groupDashboardHistory(
      [
        _point(5800, start, 10),
        _point(5800, start.add(const Duration(seconds: 40)), 12),
        _point(5800, start.add(const Duration(minutes: 2)), 15),
      ],
      const [DashboardMetricSeries(5800, 'Giao (+)')],
      energy: true,
    );

    expect(buckets, hasLength(2));
    expect(buckets[0].values[5800], 12);
    expect(buckets[1].time, start.add(const Duration(minutes: 2)));
    expect(buckets[1].values[5800], 15);
  });

  testWidgets('meter metric block opens a history chart modal', (tester) async {
    const user = AuthUser(
      id: '7',
      displayName: 'Operator',
      accountType: MobileAccountType.stationTechnician,
      accessToken: 'jwt',
    );
    final requests = <Map<String, dynamic>>[];
    final repository = StationsRepository(
      user,
      client: MockClient((request) async {
        expect(request.url.path, '/api/dashboard_thongkesolieu');
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        requests.add(payload);
        expect(payload['v_idthietbi'], '42');
        expect(payload['v_ioa'], '5073,5074,5075');
        expect(payload['v_denngay'], _dateString(DateTime.now()));
        final now = DateTime.now();
        final apiTime =
            '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} 10:00:00';
        return http.Response(
          jsonEncode([
            {
              'json_data': {
                'cambien': [
                  {
                    'ioa_diachi': 5073,
                    'time': apiTime,
                    'value': 12.5,
                  },
                  {
                    'ioa_diachi': 5074,
                    'time': apiTime,
                    'value': 10.5,
                  },
                ],
              },
            },
          ]),
          200,
        );
      }),
    );
    const site = Site(
      '01',
      'TBA 01',
      '',
      {},
      [Asset('42', 'Công tơ tổng', Module.station, 'AMI', '', {}, [])],
      [],
      {},
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MeterHistoryChartsPage(site: site, repository: repository),
      ),
    ));
    await tester.tap(find.text('Công suất tác dụng'));
    await tester.pumpAndSettle();

    expect(find.text('Lịch sử Công suất tác dụng'), findsOneWidget);
    expect(find.textContaining('2 mẫu · 1 thời điểm'), findsOneWidget);
    expect(find.text('Xem biểu đồ'), findsNothing);
    expect(find.text('14 ngày'), findsNothing);
    expect(find.byTooltip('Chia sẻ biểu đồ PNG'), findsOneWidget);
    expect(requests, hasLength(1));
    expect(
      _parseDate(requests.single['v_denngay'] as String)
          .difference(_parseDate(requests.single['v_tungay'] as String))
          .inDays,
      1,
    );

    final chart = find.byKey(const ValueKey('metric-history-chart'));
    final chartSize = tester.getSize(chart);
    final chartOrigin = tester.getTopLeft(chart);
    final spotX = 54 + (chartSize.width - 64) / 2;
    await tester.tapAt(chartOrigin + Offset(spotX, 14));
    await tester.pump();
    expect(find.textContaining('12.500 kW'), findsOneWidget);

    final firstLegend = find.byType(FilterChip).first;
    await tester.ensureVisible(firstLegend);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(firstLegend).selected, isTrue);
    await tester.tap(firstLegend);
    await tester.pump();
    expect(tester.widget<FilterChip>(firstLegend).selected, isFalse);
    expect(find.textContaining('12.500 kW'), findsNothing);

    await tester.tapAt(tester.getTopLeft(chart) + Offset(spotX, 151));
    await tester.pump();
    expect(find.textContaining('10.500 kW'), findsOneWidget);

    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(
      _parseDate(requests.last['v_denngay'] as String)
          .difference(_parseDate(requests.last['v_tungay'] as String))
          .inDays,
      6,
    );
    expect(tester.takeException(), isNull);
  });
}

String _dateString(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

DateTime _parseDate(String date) {
  final parts = date.split('/');
  return DateTime(
      int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
}

DashboardHistoryPoint _point(int ioa, DateTime time, num value) =>
    DashboardHistoryPoint(
      ioa: ioa,
      time: time,
      value: value,
      label: 'IOA $ioa',
      unit: 'kW',
    );
