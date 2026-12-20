import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/mock_repository.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/modules.dart';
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
      for (final i in [1, 2, 3, 4, 0]) {
        await t.tap(find.byType(NavigationDestination).at(i));
        await t.pumpAndSettle();
      }
    });
  }
}
