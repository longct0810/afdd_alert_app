import '../brand.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_repository.dart';
import '../services/auth_session_store.dart';
import '../smartgrid/grid_shell.dart';
import '../smartgrid/stations_repository.dart';
import '../smartgrid/domain.dart';
import '../smartgrid/mock_repository.dart';

class LoginScreen extends StatefulWidget {
  final AuthRepository authRepository;
  final AuthSessionStore sessionStore;
  final GridRepository Function(AuthUser)? repositoryBuilder;

  const LoginScreen({
    super.key,
    this.repositoryBuilder,
    this.sessionStore = const DeviceAuthSessionStore(),
    this.authRepository = const SmartGridAuthRepository(),
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isSubmitting = false;
  bool _rememberAccount = false;
  bool _keepSignedIn = true;
  String? _storageError;

  @override
  void initState() {
    super.initState();
    _loadSavedAccount();
  }

  Future<void> _loadSavedAccount() async {
    try {
      final account = await widget.sessionStore.readAccount();
      if (mounted && account != null) {
        setState(() {
          _usernameController.text = account;
          _rememberAccount = true;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(
            () => _storageError = 'Không đọc được tài khoản đã lưu: $error');
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final account = _usernameController.text.trim();
      final user = await widget.authRepository.signIn(
        LoginRequest(
          username: account,
          password: _passwordController.text,
        ),
      );
      if (!mounted) return;
      final persistenceErrors = <String>[];
      try {
        await widget.sessionStore
            .saveAccount(_rememberAccount ? account : null);
      } on Exception catch (error) {
        persistenceErrors.add(error.toString());
      }
      try {
        if (_keepSignedIn) {
          await widget.sessionStore.clearSession();
          await widget.sessionStore.saveSession(user);
        } else {
          await widget.sessionStore.clearSession();
        }
      } on Exception catch (error) {
        persistenceErrors.add(error.toString());
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => GridShell(
                user: user,
                sessionStore: widget.sessionStore,
                repository: widget.repositoryBuilder?.call(user) ??
                    StationsRepository(user),
                profile: switch (user.accountType) {
                  MobileAccountType.allBranches => Profile.manager,
                  MobileAccountType.stationTechnician => Profile.technician,
                  MobileAccountType.ami => Profile.ami,
                  MobileAccountType.dreamHome => Profile.home,
                })),
      );
      if (persistenceErrors.isNotEmpty) {
        messenger.showSnackBar(SnackBar(
            content: Text(
                'Đăng nhập thành công nhưng không lưu được tùy chọn phiên: ${persistenceErrors.join(' • ')}')));
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể hoàn tất đăng nhập: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng nhập'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AutofillGroup(
                      child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AmissLogo(size: 64),
                        const SizedBox(height: 12),
                        const Text(
                          'Đăng nhập hệ thống',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1055BF),
                          ),
                        ),
                        const Text(
                          'Phạm vi truy cập được xác định theo loại tài khoản.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: Color(0xFF475569)),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _usernameController,
                          autofillHints: const [AutofillHints.username],
                          autocorrect: false,
                          enabled: !_isSubmitting,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Tài khoản / Số điện thoại',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Vui lòng nhập tài khoản'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          autofillHints: const [AutofillHints.password],
                          enabled: !_isSubmitting,
                          autocorrect: false,
                          enableSuggestions: false,
                          obscureText: !_isPasswordVisible,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _signIn(),
                          decoration: InputDecoration(
                            labelText: 'Mật khẩu',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _isPasswordVisible
                                  ? 'Ẩn mật khẩu'
                                  : 'Hiện mật khẩu',
                              onPressed: () => setState(
                                () => _isPasswordVisible = !_isPasswordVisible,
                              ),
                              icon: Icon(
                                _isPasswordVisible
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                          ),
                          validator: (value) => value == null || value.isEmpty
                              ? 'Vui lòng nhập mật khẩu'
                              : null,
                        ),
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _rememberAccount,
                          onChanged: _isSubmitting
                              ? null
                              : (value) => setState(
                                  () => _rememberAccount = value ?? false),
                          title: const Text('Ghi nhớ tài khoản'),
                          subtitle: const Text(
                              'Chỉ lưu tên tài khoản, không lưu mật khẩu.'),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _keepSignedIn,
                          onChanged: _isSubmitting
                              ? null
                              : (value) => setState(
                                  () => _keepSignedIn = value ?? false),
                          title: const Text('Duy trì đăng nhập'),
                          subtitle: const Text(
                              'Lưu phiên bảo mật trên thiết bị này.'),
                        ),
                        if (_storageError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _storageError!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error),
                            ),
                          ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _isSubmitting ? null : _signIn,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1055BF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('ĐĂNG NHẬP'),
                        ),
                      ],
                    ),
                  )),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
