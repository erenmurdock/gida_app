import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tüm testlerden önce çalışır (Flutter'ın test yapılandırma kancası).
///
/// Testlerde gerçek konum eklentisi yoktur; yanıtsız platform çağrıları
/// paralel test çalıştırmayı kilitleyebildiği için konum kanalı burada
/// "konum servisi kapalı" diye yanıtlanır. Uygulama da bu durumda varsayılan
/// konumu (Moda) kullanır.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async => switch (call.method) {
          'isLocationServiceEnabled' => false,
          _ => null,
        },
      );
  await testMain();
}
