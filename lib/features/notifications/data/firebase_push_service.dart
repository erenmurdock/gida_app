import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../domain/notification_channels.dart';
import 'push_service.dart';

/// Android: FCM token/izin + ön planda yerel bildirim. `Firebase.initializeApp`
/// çağrılmış olmalı (bkz. `initFirebaseIfNeeded`).
class FirebasePushService implements PushService {
  FirebasePushService({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? local,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _local = local ?? FlutterLocalNotificationsPlugin();

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;

  Future<void>? _initialized;
  int _nextId = 0;
  final _taps = StreamController<Map<String, String>>.broadcast();

  @override
  bool get isAvailable => true;

  @override
  Stream<Map<String, String>> get onNotificationTap => _taps.stream;

  @override
  Future<void> initialize() => _initialized ??= _initialize();

  Map<String, String>? _decodePayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      return {for (final e in decoded.entries) '${e.key}': '${e.value}'};
    } on FormatException {
      return null;
    }
  }

  Map<String, String> _stringify(Map<String, dynamic> data) => {
    for (final e in data.entries) e.key: e.value.toString(),
  };

  @override
  Future<Map<String, String>?> getInitialTapData() async {
    await initialize();
    final message = await _messaging.getInitialMessage();
    if (message != null) return _stringify(message.data);
    final details = await _local.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      return _decodePayload(details?.notificationResponse?.payload);
    }
    return null;
  }

  Future<void> _initialize() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      // Ön planda gösterdiğimiz yerel bildirime dokunma.
      onDidReceiveNotificationResponse: (response) {
        final data = _decodePayload(response.payload);
        if (data != null) _taps.add(data);
      },
    );
    // Arka plandaki (sistemin gösterdiği) FCM bildirimine dokunma.
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _taps.add(_stringify(message.data)),
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final channel in NotificationChannels.all) {
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id,
          channel.name,
          description: channel.description,
          importance: Importance.high,
        ),
      );
    }
    FirebaseMessaging.onMessage.listen(_show);
  }

  Future<void> _show(RemoteMessage message) async {
    final data = _stringify(message.data);
    final notification = message.notification;
    if (notification == null) return;
    final channel = NotificationChannels.byId(
      notification.android?.channelId ?? data['tur'],
    );
    await _local.show(
      id: _nextId++,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  @override
  Future<bool> isPermissionGranted() async {
    final settings = await _messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  // firebase_messaging 17'de bu üç üye deprecated; yenisi (register /
  // onRegistered) FID döndürür. Sunucudaki postacı (FCM HTTP v1 `message.token`)
  // klasik kayıt token'ını bekler, bu yüzden bilerek eski API kullanılır.
  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;
}
