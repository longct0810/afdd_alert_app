import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/mock_repository.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/ami_tickets.dart';
import 'package:afdd_alert_app/smartgrid/modules.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Close a tracked incident and retain its history', (t) async {
    await t.pumpWidget(const MaterialApp(home: GridShell()));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.notifications_none));
    await t.pumpAndSettle();
    await t.tap(find.text('Cảnh báo hồ quang'));
    await t.pumpAndSettle();
    for (final action in [
      'Tiếp nhận',
      'Giao việc',
      'Xác minh kết quả',
      'Đóng phiếu'
    ]) {
      final field = find.byType(TextField);
      await t.scrollUntilVisible(field, 150,
          scrollable: find.byType(Scrollable).first);
      await t.enterText(field, 'Đội 2');
      final button = find.widgetWithText(FilledButton, action);
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pumpAndSettle();
    }
    expect(find.text('Đã đóng'), findsOneWidget);
    await t.tap(find.byIcon(Icons.arrow_back));
    await t.pumpAndSettle();
    expect(find.text('Cảnh báo hồ quang'), findsNothing);
    await t.tap(find.text('Tất cả'));
    await t.pumpAndSettle();
    expect(find.text('Cảnh báo hồ quang'), findsOneWidget);
  });
  testWidgets('Area search switches to the owning station', (t) async {
    await t.pumpWidget(const MaterialApp(home: GridShell()));
    await t.pumpAndSettle();
    await t.tap(find.text('Toàn khu vực'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'MBA-02');
    await t.pumpAndSettle();
    await t.tap(find.text('MBA-02 • Máy biến áp'));
    await t.pumpAndSettle();
    expect(find.text('Đống Đa • TBA 02'), findsOneWidget);
    expect(find.text('54% tải'), findsOneWidget);
  });
  testWidgets('AMI overview reports connectivity and missing daily readings',
      (t) async {
    const user = AuthUser(
        id: 'ami', displayName: 'AMI', accountType: MobileAccountType.ami);
    await t.pumpWidget(MaterialApp(
        home: GridShell(
            user: user, repository: MockGridRepository(Profile.ami))));
    await t.pumpAndSettle();

    expect(find.text('Tình trạng điểm đo hôm nay'), findsOneWidget);
    expect(find.text('Kết nối: 7/8'), findsOneWidget);
    expect(find.text('Có dữ liệu: 5/8'), findsOneWidget);
    expect(find.text('Điểm đo chưa có dữ liệu trong ngày'), findsOneWidget);
    expect(find.text('Công tơ 6'), findsOneWidget);
    expect(find.text('Công tơ 8'), findsOneWidget);

    await t.tap(find.byType(NavigationDestination).at(1));
    await t.pumpAndSettle();
    expect(find.text('Phiếu yêu cầu xử lý'), findsOneWidget);
    expect(find.text('Thiếu 2 công tơ'), findsOneWidget);
    expect(find.byKey(const ValueKey('ami-ticket-SG-079')), findsOneWidget);
    expect(find.text('Chờ xác minh'), findsOneWidget);
  });
  testWidgets('AMI request can be created, accepted, processed and closed',
      (t) async {
    await t
        .pumpWidget(const MaterialApp(home: GridShell(profile: Profile.ami)));
    await t.pumpAndSettle();

    final createButton =
        find.widgetWithText(FilledButton, 'Tạo phiếu yêu cầu xử lý').first;
    await t.scrollUntilVisible(createButton, 180,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(createButton);
    await t.pumpAndSettle();
    expect(find.text('Nhân viên hiện trường'), findsOneWidget);

    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Đội hiện trường 1').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).last, 'Kiểm tra modem AMI');
    await t.tap(find.widgetWithText(FilledButton, 'Tạo phiếu'));
    await t.pumpAndSettle();

    expect(find.text('Yêu cầu xử lý mất dữ liệu'), findsOneWidget);
    expect(find.text('Đã tạo phiếu • Đội hiện trường 1'), findsOneWidget);
    await t.tap(find.byIcon(Icons.arrow_back));
    await t.pumpAndSettle();
    expect(find.text('Phiếu yêu cầu gần đây'), findsOneWidget);
    expect(find.byType(AmiTicketCard), findsOneWidget);
    await t.ensureVisible(find.byType(AmiTicketCard));
    await t.pumpAndSettle();
    await t.tap(find.byType(AmiTicketCard));
    await t.pumpAndSettle();
    for (final action in [
      'Tiếp nhận',
      'Giao việc',
      'Xác minh kết quả',
      'Đóng phiếu'
    ]) {
      if (action != 'Tiếp nhận') {
        await t.scrollUntilVisible(find.byType(TextField), 150,
            scrollable: find.byType(Scrollable).first);
        await t.enterText(find.byType(TextField), 'Đã kiểm tra hiện trường');
      }
      final actionButton = find.widgetWithText(FilledButton, action);
      await t.scrollUntilVisible(actionButton, 150,
          scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(actionButton);
      await t.pumpAndSettle();
    }
    expect(find.text('Đã đóng'), findsOneWidget);
  });
  test('Access is scoped and stale updates are rejected', () async {
    final repo = MockGridRepository(Profile.technician);
    final sites = await repo.load();
    final first = sites.first;
    expect(first.devices(Module.meter), isEmpty);
    expect(first.allows(first.asset('MCCB-01'), Grant.request), isTrue);
    expect(
        sites.last.allows(sites.last.asset('MCCB-02'), Grant.request), isFalse);
    final e = first.events.first;
    expect((await repo.advance(first.id, e, 'ok')).stage, Stage.accepted);
    await expectLater(repo.advance(first.id, e, 'again'), throwsStateError);
  });
  for (final p in Profile.values) {
    testWidgets('Mobile navigation ${p.name}', (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(MaterialApp(home: GridShell(profile: p)));
      await t.pumpAndSettle();
      if (p == Profile.manager) {
        for (final m in Module.values) {
          final tile = find.text(m.title).first;
          await t.ensureVisible(tile);
          await t.pumpAndSettle();
          await t.tap(tile);
          await t.pumpAndSettle();
          expect(find.byType(ModuleOverview), findsOneWidget);
          await t.tap(find.byIcon(Icons.arrow_back));
          await t.pumpAndSettle();
        }
      }
      final indexes = p == Profile.home ? [1, 2, 3, 0] : [1, 2, 3, 4, 0];
      for (final i in indexes) {
        await t.tap(find.byType(NavigationDestination).at(i));
        await t.pumpAndSettle();
      }
    });
  }
}
