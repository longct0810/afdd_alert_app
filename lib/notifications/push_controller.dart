import 'dart:async';

import 'package:flutter/foundation.dart';
import '../services/auth_repository.dart';
import 'push_registration.dart';

enum PushPermission { notDetermined, denied, authorized }

class PushNotice {
  final String id, title, body;
  const PushNotice({required this.id, required this.title, required this.body});

  factory PushNotice.fromJson(Map<String, dynamic> json) {
    String text(String key, int limit) {
      final raw = json[key];
      if (raw is! String) return '';
      return raw.length > limit ? raw.substring(0, limit) : raw;
    }

    return PushNotice(
      id: text('id', 256),
      title: text('title', 256),
      body: text('body', 4000),
    );
  }
  Map<String, String> toJson() => {'id': id, 'title': title, 'body': body};
}

abstract interface class PushGateway {
  bool get supported;
  Stream<String> get tokenChanges;
  Stream<PushNotice> get foreground;
  Stream<PushNotice> get opened;
  Future<void> initialize();
  Future<bool> readEnabled();
  Future<void> saveEnabled(bool enabled);
  Future<PushPermission> permission({bool request = false});
  Future<String?> token();
  Future<void> setEnabled(bool enabled);
  Future<void> revoke();
  Future<void> show(PushNotice notice);
  Future<PushNotice?> initialNotice();
}

class PushController extends ChangeNotifier {
  final PushGateway gateway;
  final PushRegistration? registration;
  bool registered = false;
  bool _hasAccount = false;
  bool _disabling = false;
  bool initialized = false, busy = false, enabled = false;
  String? token, error;
  PushPermission permission = PushPermission.notDetermined;
  PushNotice? pendingNotice;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _seen = <String>{};
  final _openedIds = <String>{};
  bool _disposed = false;

  PushController(this.gateway, {this.registration});

  Future<void> setAccount(AuthUser? user) async {
    if (!supported || registration == null) return;
    try {
      await registration!.setAccount(user);
    } catch (_) {
      error = 'Chưa hủy đăng ký thông báo với SmartGrid. Vui lòng thử lại.';
      _changed();
      rethrow;
    }
    _hasAccount = user != null;
    if (user == null) {
      registered = false;
      _changed();
      return;
    }
    if (initialized) await _syncRegistration();
  }

  Future<void> _syncRegistration() async {
    if (registration == null) return;
    registered = false;
    try {
      await registration!.sync(canReceive ? token : null);
      registered = _hasAccount && canReceive && token?.isNotEmpty == true;
    } catch (_) {
      error = 'Chưa đồng bộ đăng ký thông báo với SmartGrid. Hãy thử làm mới.';
    }
    _changed();
  }

  bool get supported => gateway.supported;
  bool get canReceive =>
      initialized && enabled && permission == PushPermission.authorized;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    if (busy || initialized || !supported) return;
    busy = true;
    error = null;
    _changed();
    try {
      await gateway.initialize();
      if (_disposed) return;
      if (_subscriptions.isEmpty) {
        _subscriptions.add(
          gateway.tokenChanges.listen(
            (value) {
              if (canReceive && !_disabling) {
                token = value;
                _changed();
                unawaited(
                  _syncRegistration().then((_) => _changed()).catchError((
                    Object _,
                  ) {
                    error =
                        'Chưa đăng ký được mã FCM với SmartGrid. Hãy thử làm mới.';
                    _changed();
                  }),
                );
              }
            },
            onError: (Object _) {
              error = 'Chưa cập nhật được mã FCM. Hãy thử làm mới.';
              _changed();
            },
          ),
        );
        _subscriptions.add(
          gateway.foreground.listen((notice) async {
            if (!canReceive || !_remember(notice)) return;
            try {
              await gateway.show(notice);
            } catch (_) {
              error =
                  'Không hiển thị được thông báo. Kiểm tra cài đặt thông báo của điện thoại.';
              _changed();
            }
          }),
        );
        _subscriptions.add(gateway.opened.listen(_open));
      }
      enabled = await gateway.readEnabled();
      permission = await gateway.permission();
      await gateway.setEnabled(
        enabled && permission == PushPermission.authorized,
      );
      initialized = true;
      // Opening an existing notification must not depend on token registration.
      final initial = await gateway.initialNotice();
      if (initial != null) _open(initial);
      if (enabled && permission == PushPermission.authorized) {
        token = await gateway.token();
      }
      await _syncRegistration();
    } catch (_) {
      error =
          'Chưa kết nối được Firebase. Kiểm tra mạng, Google Play services và cấu hình ứng dụng rồi thử lại.';
    } finally {
      busy = false;
      _changed();
    }
  }

  bool _remember(PushNotice notice) {
    if (notice.id.isEmpty) return true;
    if (_seen.contains(notice.id)) return false;
    if (_seen.length >= 100) _seen.remove(_seen.first);
    _seen.add(notice.id);
    return true;
  }

  void _open(PushNotice notice) {
    if (notice.id.isNotEmpty) {
      if (_openedIds.contains(notice.id)) return;
      if (_openedIds.length >= 100) _openedIds.remove(_openedIds.first);
      _openedIds.add(notice.id);
    }
    pendingNotice = notice;
    _changed();
  }

  PushNotice? takeNotice() {
    final notice = pendingNotice;
    pendingNotice = null;
    return notice;
  }

  Future<void> enable() async {
    if (!initialized) await initialize();
    if (!initialized || busy) return;
    busy = true;
    error = null;
    _changed();
    try {
      permission = await gateway.permission(request: true);
      enabled = permission == PushPermission.authorized;
      await gateway.saveEnabled(enabled);
      await gateway.setEnabled(enabled);
      token = enabled ? await gateway.token() : null;
      await _syncRegistration();
      if (enabled && (token == null || token!.isEmpty)) {
        error = 'Đã bật quyền nhưng chưa lấy được mã FCM. Hãy thử làm mới.';
      }
    } catch (_) {
      error = 'Chưa bật được thông báo Firebase. Vui lòng thử lại khi có mạng.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> refresh() async {
    if (!initialized) {
      await initialize();
      return;
    }
    if (busy) return;
    busy = true;
    error = null;
    _changed();
    try {
      permission = await gateway.permission();
      final active = enabled && permission == PushPermission.authorized;
      await gateway.setEnabled(active);
      token = active ? await gateway.token() : null;
      await _syncRegistration();
      if (active && (token == null || token!.isEmpty)) {
        error = 'Chưa lấy được mã FCM. Hãy thử lại.';
      }
    } catch (_) {
      token = null;
      error = 'Không làm mới được trạng thái Firebase. Vui lòng kiểm tra mạng.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> disable() async {
    if (!initialized || busy) return;
    busy = true;
    _disabling = true;
    error = null;
    _changed();
    try {
      await registration?.sync(null);
      registered = false;
      await gateway.setEnabled(false);
      await gateway.revoke();
      await gateway.saveEnabled(false);
      enabled = false;
      token = null;
    } catch (_) {
      error = 'Chưa hoàn tất tắt thông báo. Vui lòng thử lại.';
    } finally {
      _disabling = false;
      busy = false;
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
