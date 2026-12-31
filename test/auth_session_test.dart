import 'package:afdd_alert_app/screens/login_screen.dart';
import 'package:afdd_alert_app/screens/role_selector_screen.dart';
import 'package:afdd_alert_app/services/auth_repository.dart';
import 'package:afdd_alert_app/services/auth_session_store.dart';
import 'package:afdd_alert_app/smartgrid/domain.dart';
import 'package:afdd_alert_app/smartgrid/grid_shell.dart';
import 'package:afdd_alert_app/smartgrid/mock_repository.dart';
import 'package:afdd_alert_app/smartgrid/stations_repository.dart';
import 'package:afdd_alert_app/widgets/personal_account_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const user = AuthUser(
  id: '7',
  categoryId: '001001002001',
  displayName: 'Operator',
  accountType: MobileAccountType.stationTechnician,
  accessToken: 'jwt',
);

class MemoryAuthSessionStore implements AuthSessionStore {
  AuthUser? user;
  String? account;

  @override
  Future<void> clearSession() async => user = null;

  @override
  Future<String?> readAccount() async => account;

  @override
  Future<AuthUser?> readSession() async => user;

  @override
  Future<void> saveAccount(String? value) async => account = value;

  @override
  Future<void> saveSession(AuthUser value) async => user = value;
}

class TestAuthRepository implements AuthRepository {
  @override
  Future<AuthUser> signIn(LoginRequest request) async => user;
}

GridRepository testRepository(AuthUser _) =>
    MockGridRepository(Profile.technician);

void main() {
  test('device store keeps session secure and account separate', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    const store = DeviceAuthSessionStore();

    await store.saveSession(user);
    await store.saveAccount('operator');

    final restored = await store.readSession();
    expect(restored?.id, user.id);
    expect(restored?.categoryId, user.categoryId);
    expect(restored?.accessToken, user.accessToken);
    expect(restored?.accountType, user.accountType);
    expect(await store.readAccount(), 'operator');

    await store.clearSession();
    expect(await store.readSession(), isNull);
    expect(await store.readAccount(), 'operator');
  });

  testWidgets('restores a saved session without showing the role selector',
      (tester) async {
    final store = MemoryAuthSessionStore()..user = user;
    await tester.pumpWidget(MaterialApp(
        home: RoleSelectorScreen(
            sessionStore: store, repositoryBuilder: testRepository)));
    await tester.pumpAndSettle();

    expect(find.text('Tổng quan'), findsOneWidget);
    expect(find.text('TRẢI NGHIỆM DỮ LIỆU MẪU'), findsNothing);
    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalAccountView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('restored session uses the live stations repository',
      (tester) async {
    final store = MemoryAuthSessionStore()..user = user;
    await tester
        .pumpWidget(MaterialApp(home: RoleSelectorScreen(sessionStore: store)));
    await tester.pumpAndSettle();

    final shell = tester.widget<GridShell>(find.byType(GridShell));
    expect(shell.repository, isA<StationsRepository>());
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('prefills the saved account and persists login by choice',
      (tester) async {
    final store = MemoryAuthSessionStore()..account = 'operator';
    await tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            authRepository: TestAuthRepository(),
            sessionStore: store,
            repositoryBuilder: testRepository)));
    await tester.pumpAndSettle();

    final accountField =
        tester.widget<TextFormField>(find.byType(TextFormField).first);
    expect(accountField.controller!.text, 'operator');
    final passwordBottom =
        tester.getBottomLeft(find.byType(TextFormField).at(1)).dy;
    final rememberTop = tester
        .getTopLeft(find.ancestor(
            of: find.text('Ghi nhớ tài khoản'),
            matching: find.byType(CheckboxListTile)))
        .dy;
    expect(rememberTop, greaterThan(passwordBottom));
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(store.account, 'operator');
    expect(store.user, user);
    expect(find.byType(GridShell), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opt-outs remove the remembered account and session',
      (tester) async {
    final store = MemoryAuthSessionStore()
      ..account = 'operator'
      ..user = user;
    await tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            authRepository: TestAuthRepository(),
            sessionStore: store,
            repositoryBuilder: testRepository)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Ghi nhớ tài khoản'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghi nhớ tài khoản'));
    await tester.ensureVisible(find.text('Duy trì đăng nhập'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duy trì đăng nhập'));
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.ensureVisible(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pumpAndSettle();

    expect(store.account, isNull);
    expect(store.user, isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
