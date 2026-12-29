import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/smartgrid/ami_alerts.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class AlertTestRepository extends StationsRepository {
  final List<AmiOperationalAlert> alerts;
  AlertTestRepository(this.alerts)
      : super(const AuthUser(
            id: '18',
            categoryId: '001001',
            displayName: 'AMI',
            accountType: MobileAccountType.ami,
            accessToken: 'test'));

  @override
  Future<List<AmiOperationalAlert>> loadAmiOperationalAlerts(
          {String? categoryId, String type = '-1', String? meterId}) async =>
      alerts;
}

void main() {
  final activeAlert = AmiOperationalAlert(
    sourceAlertKey: List.filled(64, 'a').join(),
    meterId: '1234567890',
    customerName: 'Khách hàng A',
    alertTime: '29/12/2026 08:15',
    latestAlertTime: '29/12/2026 09:23',
    alertType: 'Mất dữ liệu',
    description: 'Chưa nhận dữ liệu trong ngày',
    sequence: '1',
    incident: const Incident(
      'e4e79751-6701-4f61-94d9-bda08a8a2658',
      '1234567890',
      'Mất dữ liệu',
      '2026-12-29T02:23:00Z',
      'Kiểm tra modem',
      stage: Stage.assigned,
      assignee: 'Đội hiện trường 1',
      version: 3,
      history: ['Đã tạo phiếu', 'Đã giao Đội hiện trường 1'],
    ),
  );
  final untrackedAlert = AmiOperationalAlert(
    sourceAlertKey: List.filled(64, 'b').join(),
    meterId: '1234567891',
    customerName: 'Khách hàng B',
    alertTime: '29/12/2026 08:30',
    latestAlertTime: '29/12/2026 09:30',
    alertType: 'Mất kết nối',
    description: 'Thiết bị chưa gửi dữ liệu mới',
    sequence: '2',
  );

  testWidgets('alert center filters by processing status and search',
      (tester) async {
    final repository = AlertTestRepository([activeAlert, untrackedAlert]);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiAlertsPage(
                    repository: repository, categoryId: '001001')))));
    await tester.pumpAndSettle();

    expect(find.text('Đang hiển thị 2/2'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Chưa lập phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Đang hiển thị 1/2'), findsOneWidget);
    expect(find.text('Mất dữ liệu'), findsNothing);
    expect(find.text('Mất kết nối'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('ami-alert-search')), 'Khách hàng B');
    await tester.pumpAndSettle();
    expect(find.text('Mất kết nối'), findsOneWidget);
    expect(find.text('Khách hàng A'), findsNothing);
  });

  testWidgets('alert detail shows ticket history and assigned team',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiAlertsPage(
                    repository: AlertTestRepository([activeAlert]),
                    categoryId: '001001')))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chi tiết'));
    await tester.pumpAndSettle();

    expect(find.text('Phiếu xử lý: Đang xử lý'), findsOneWidget);
    expect(find.text('Đội phụ trách: Đội hiện trường 1'), findsOneWidget);
    expect(find.text('Đã giao Đội hiện trường 1'), findsOneWidget);
    expect(find.text('Tạo phiếu xử lý'), findsNothing);
  });

  testWidgets(
      'tracked alert opens its linked incident without creating another ticket',
      (tester) async {
    Incident? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiAlertsPage(
      repository: AlertTestRepository([activeAlert]),
      categoryId: '001001',
      onOpenTicket: (incident) => selected = incident,
      onCreateTicket: (_) async => fail('Existing ticket must be opened'),
    )))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chi tiết'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mở phiếu xử lý'));
    await tester.tap(find.text('Mở phiếu xử lý'));
    await tester.pumpAndSettle();
    expect(selected?.id, activeAlert.incident!.id);
    expect(find.text('Tạo phiếu xử lý'), findsNothing);
  });

  testWidgets('untracked alert can open the ticket request flow',
      (tester) async {
    AmiOperationalAlert? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AmiAlertsPage(
                    repository: AlertTestRepository([untrackedAlert]),
                    categoryId: '001001',
                    canCreateTicket: true,
                    onCreateTicket: (alert) async {
                      selected = alert;
                    })))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chi tiết'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo phiếu xử lý'));
    await tester.pumpAndSettle();

    expect(selected?.sourceAlertKey, untrackedAlert.sourceAlertKey);
  });
}
