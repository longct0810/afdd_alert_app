import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:afdd_alert_app/smartgrid/mock_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:afdd_alert_app/main.dart';
import 'package:afdd_alert_app/screens/login_screen.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('login opens without requesting a client-selected role',
      (WidgetTester tester) async {
    await tester.pumpWidget(const AfddAlertApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('ĐĂNG NHẬP HỆ THỐNG'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập'), findsOneWidget);
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập tài khoản'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
  });

  testWidgets('successful login opens customer bottom navigation',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            repositoryBuilder: (user) => MockGridRepository(
                user.accountType == MobileAccountType.dreamHome
                    ? Profile.home
                    : Profile.technician),
            authRepository:
                const _TestAuthRepository(MobileAccountType.dreamHome))));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tài khoản / Số điện thoại'),
      'user@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      'demo-password',
    );
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Dreamhome'), findsOneWidget);
    expect(find.text('Nhà'), findsOneWidget);
    expect(find.text('Thiết bị'), findsOneWidget);
    await tester.tap(find.text('Cảnh báo'));
    await tester.pumpAndSettle();
    expect(find.text('Cảnh báo hiện tại'), findsOneWidget);
  });

  testWidgets('station technician login opens its scoped destinations',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            repositoryBuilder: (user) => MockGridRepository(
                user.accountType == MobileAccountType.dreamHome
                    ? Profile.home
                    : Profile.technician),
            authRepository: const _TestAuthRepository(
                MobileAccountType.stationTechnician))));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tài khoản / Số điện thoại'),
      'operator',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      'demo-password',
    );
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(find.text('Amiss Mobile'), findsOneWidget);
    expect(find.textContaining('Kỹ thuật trạm'), findsOneWidget);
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
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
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
  await tester.ensureVisible(link);
  await tester.pumpAndSettle();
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
  final MobileAccountType accountType;

  const _TestAuthRepository(this.accountType);

  @override
  Future<AuthUser> signIn(LoginRequest request) async => AuthUser(
      id: '1',
      accessToken: 'test',
      displayName: 'Điều hành viên',
      accountType: accountType);
}
