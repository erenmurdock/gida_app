import 'package:flutter/foundation.dart';
import 'package:gida_app/core/crash/crash_reporter.dart';

/// Çağrıları kaydeden sahte raporlayıcı.
class FakeCrashReporter implements CrashReporter {
  final errors = <({Object error, bool fatal, String? reason})>[];
  final flutterErrors = <FlutterErrorDetails>[];
  final keys = <String, String>{};
  final userIds = <String>[];
  int clearCalls = 0;
  bool? collectionEnabled;

  @override
  bool get isActive => collectionEnabled ?? false;

  @override
  Future<void> setCollectionEnabled(bool enabled) async =>
      collectionEnabled = enabled;

  @override
  Future<void> setUserId(String userId) async => userIds.add(userId);

  @override
  Future<void> clearUserId() async => clearCalls++;

  @override
  Future<void> setKey(String key, String value) async => keys[key] = value;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  }) async => errors.add((error: error, fatal: fatal, reason: reason));

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async =>
      flutterErrors.add(details);
}
