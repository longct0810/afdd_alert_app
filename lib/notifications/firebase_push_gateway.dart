import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import 'push_controller.dart';

const channelId = 'amiss_general';
const _enabledKey = 'amiss.notifications.enabled';
const _webVapidKey =
    'BKnilp4palWP-_iQTL0F_h0KhCDA-NzH3bhoYF3dwIyvfaVTqLnxC_hFxALz4LCvoHQF43Kw02TZRkT4scMROSI';

@pragma('vm:entry-point')
Future<void> firebaseBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp().timeout(const Duration(seconds: 10));
  // Notification payloads are displayed by Android in the background. Do not
  // show them again or log payloads/tokens. Data-only pushes aren't used here.
}

class FirebasePushGateway implements PushGateway {
  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  final _openedLocal = StreamController<PushNotice>.broadcast();
  final _opened = StreamController<PushNotice>.broadcast();
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  @override
  bool get supported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  @override
  // Console test messages target FCM registration tokens. Keep token mode,
  // rather than switching this app to the optional FID registration mode.
  // ignore: deprecated_member_use
  Stream<String> get tokenChanges => _messaging.onTokenRefresh;
  @override
  Stream<PushNotice> get foreground => FirebaseMessaging.onMessage
      .where((message) => message.notification != null)
      .map(_notice);
  @override
  Stream<PushNotice> get opened => _opened.stream;

  PushNotice _notice(RemoteMessage message) => PushNotice.fromJson({
    'id': message.messageId ?? '',
    'title': message.notification?.title ?? 'Amiss Mobile',
    'body': message.notification?.body ?? '',
  });
  void _onLocalOpen(NotificationResponse response) {
    try {
      final raw = jsonDecode(response.payload ?? '');
      if (raw is Map<String, dynamic>) {
        _openedLocal.add(PushNotice.fromJson(raw));
      }
    } on FormatException {
      /* No arbitrary URL or payload navigation. */
    }
  }

  @override
  Future<void> initialize() async {
    if (_ready) return;
    await Firebase.initializeApp(
      options: kIsWeb ? DefaultFirebaseOptions.web : null,
    ).timeout(const Duration(seconds: 10));
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundMessage);
    final localNotificationsReady = await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_amiss'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onLocalOpen,
    );
    if (localNotificationsReady == false) {
      throw StateError('Local notification initialization failed.');
    }
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            'Thông báo Amiss Mobile',
            description: 'Thông báo gửi từ Firebase Console',
            importance: Importance.high,
          ),
        );
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _opened.add(_notice(message)),
    );
    _openedLocal.stream.listen(_opened.add);
    _ready = true;
  }

  @override
  Future<bool> readEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? false;
  @override
  Future<void> saveEnabled(bool enabled) async {
    await (await SharedPreferences.getInstance()).setBool(_enabledKey, enabled);
  }

  @override
  Future<PushPermission> permission({bool request = false}) async {
    final settings = request
        ? await _messaging.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          )
        : await _messaging.getNotificationSettings();
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.authorized,
      AuthorizationStatus.denied => PushPermission.denied,
      _ => PushPermission.notDetermined,
    };
  }

  @override
  Future<String?> token() {
    // Keep using registration tokens for Firebase Console test messages.
    // ignore: deprecated_member_use
    final tokenRequest = _messaging.getToken(
      vapidKey: kIsWeb ? _webVapidKey : null,
    );
    return tokenRequest.timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    await _messaging.setAutoInitEnabled(enabled);
  }

  @override
  Future<void> revoke() async {
    // ignore: deprecated_member_use
    await _messaging.deleteToken().timeout(const Duration(seconds: 20));
    await _local.cancelAll();
  }

  @override
  Future<void> show(PushNotice notice) {
    final details = kIsWeb
        ? NotificationDetails(
            web: WebNotificationDetails(
              iconUrl: Uri(path: 'icons/Icon-192.png'),
            ),
          )
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => const NotificationDetails(
              android: AndroidNotificationDetails(
                channelId,
                'Thông báo Amiss Mobile',
                channelDescription: 'Thông báo gửi từ Firebase Console',
                importance: Importance.high,
                priority: Priority.high,
                icon: 'ic_stat_amiss',
                visibility: NotificationVisibility.private,
              ),
            ),
            TargetPlatform.iOS => const NotificationDetails(
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
            ),
            _ => throw UnsupportedError(
              'Local notifications are not configured for this platform.',
            ),
          };
    return _local.show(
      id: notice.id.hashCode & 0x7fffffff,
      title: notice.title,
      body: notice.body,
      notificationDetails: details,
      payload: jsonEncode(notice.toJson()),
    );
  }

  @override
  Future<PushNotice?> initialNotice() async {
    final remote = await _messaging.getInitialMessage().timeout(
      const Duration(seconds: 10),
    );
    if (remote != null) return _notice(remote);
    final local = await _local.getNotificationAppLaunchDetails();
    if (local?.didNotificationLaunchApp == true) {
      try {
        final raw = jsonDecode(local?.notificationResponse?.payload ?? '');
        if (raw is Map<String, dynamic>) return PushNotice.fromJson(raw);
      } on FormatException {
        /* Ignore invalid local payload. */
      }
    }
    return null;
  }
}
