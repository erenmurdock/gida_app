import 'dart:async';

import 'package:gida_app/features/notifications/data/device_token_repository.dart';
import 'package:gida_app/features/notifications/data/push_service.dart';

/// Ağsız push servisi; çağrılar [log]'a sırayla yazılır.
class FakePushService implements PushService {
  FakePushService({
    this.available = true,
    this.granted = false,
    this.grantOnRequest = true,
    this.token = 'tok-1',
    List<String>? log,
  }) : log = log ?? <String>[];

  bool available;
  bool granted;

  /// `requestPermission` çağrılınca kullanıcı izin verir mi.
  bool grantOnRequest;
  String? token;
  final List<String> log;
  Object? deleteTokenFailure;
  Object? getTokenFailure;
  int requestCalls = 0;
  final refresh = StreamController<String>.broadcast();

  @override
  bool get isAvailable => available;

  @override
  Future<void> initialize() async => log.add('initialize');

  @override
  Future<bool> isPermissionGranted() async => granted;

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    log.add('requestPermission');
    if (grantOnRequest) granted = true;
    return grantOnRequest;
  }

  @override
  Future<String?> getToken() async {
    final failure = getTokenFailure;
    if (failure != null) throw failure;
    return token;
  }

  @override
  Future<void> deleteToken() async {
    log.add('deleteToken');
    final failure = deleteTokenFailure;
    if (failure != null) throw failure;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  /// Kapalıyken dokunulan bildirimin data'sı (tek seferlik).
  Map<String, String>? initialTap;
  final taps = StreamController<Map<String, String>>.broadcast();

  @override
  Future<Map<String, String>?> getInitialTapData() async {
    final data = initialTap;
    initialTap = null;
    return data;
  }

  @override
  Stream<Map<String, String>> get onNotificationTap => taps.stream;
}

class FakeDeviceTokenRepository implements DeviceTokenRepository {
  FakeDeviceTokenRepository({List<String>? log}) : log = log ?? <String>[];

  final List<String> log;
  Object? registerFailure;
  Object? unregisterFailure;

  @override
  Future<void> register(String token) async {
    log.add('register:$token');
    final failure = registerFailure;
    if (failure != null) throw failure;
  }

  @override
  Future<void> unregister(String token) async {
    log.add('unregister:$token');
    final failure = unregisterFailure;
    if (failure != null) throw failure;
  }
}
