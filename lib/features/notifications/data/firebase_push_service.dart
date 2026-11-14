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
  Map<String, String>? _lastData;

  @override
  bool get isAvailable => true;

  @override
  Map<String, String>? get lastForegroundData => _lastData;

  @override
  Future<void> initialize() => _initialized ??= _initialize();

  Future<void> _initialize() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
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
    final data = {
      for (final e in message.data.entries) e.key: e.value.toString(),
    };
    _lastData = data;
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
