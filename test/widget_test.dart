// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:afdd_alert_app/main.dart';
import 'package:afdd_alert_app/models/afdd_models.dart';
import 'package:afdd_alert_app/screens/login_screen.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';

void main() {
  testWidgets('role selection opens login and validates required fields',
      (WidgetTester tester) async {
    await tester.pumpWidget(const AfddAlertApp());

    await tester.tap(find.text('NGƯỜI DÙNG ĐIỆN (DREAM HOME)'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập'), findsOneWidget);
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập tài khoản'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
  });

  testWidgets('successful login opens customer bottom navigation',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: LoginScreen(
            role: UserRole.customer, authRepository: _TestAuthRepository())));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tài khoản / Số điện thoại'),
      'user@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      'demo-password',
    );
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Dream Home'), findsOneWidget);
    await _openLegacy(tester);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Nhật ký'), findsOneWidget);
    expect(find.text('Tài khoản'), findsOneWidget);

    await tester.tap(find.text('Nhật ký'));
    await tester.pumpAndSettle();
    expect(find.text('Nhật ký an toàn & Sự cố'), findsOneWidget);
  });

  testWidgets('manager login opens incident and account destinations',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: LoginScreen(
            role: UserRole.manager, authRepository: _TestAuthRepository())));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tài khoản / Số điện thoại'),
      'operator',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      'demo-password',
    );
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Amiss Mobile'), findsOneWidget);
    await _openLegacy(tester);
    expect(find.text('HES - EVN / PCCC'), findsOneWidget);
    await tester.tap(find.text('Phiếu sự cố'));
    await tester.pumpAndSettle();
    expect(find.text('Phiếu sự cố'), findsWidgets);
    expect(find.text('#AFDD-2026-081 • 09:41:05'), findsOneWidget);

    await tester.tap(find.text('Tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('Điều hành viên'), findsOneWidget);
    expect(find.text('Đăng xuất'), findsOneWidget);
  });

  testWidgets('authentication errors are shown to the user',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          role: UserRole.manager,
          authRepository: _FailingAuthRepository(),
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tài khoản / Số điện thoại'),
      'operator',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      'wrong-password',
    );
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Thông tin đăng nhập không hợp lệ'), findsOneWidget);
  });
}

Future<void> _openLegacy(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.person_outline));
  await tester.pumpAndSettle();
  final link = find.text('Mở giao diện AFDD cũ');
  await tester.scrollUntilVisible(link, 200,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(link);
  await tester.pumpAndSettle();
}

class _FailingAuthRepository implements AuthRepository {
  @override
  Future<AuthUser> signIn(LoginRequest request) async {
    throw const AuthException('Thông tin đăng nhập không hợp lệ');
  }
}

class _TestAuthRepository implements AuthRepository {
  const _TestAuthRepository();
  @override
  Future<AuthUser> signIn(LoginRequest request) async => AuthUser(
      id: '1',
      accessToken: 'test',
      displayName: 'Điều hành viên',
      role: request.role);
}
