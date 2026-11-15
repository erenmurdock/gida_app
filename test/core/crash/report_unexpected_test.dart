import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/crash/crash_reporter.dart';
import 'package:gida_app/core/crash/crash_reporting.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';

import 'fake_crash_reporter.dart';

void main() {
  late FakeCrashReporter reporter;
  final originalFlutterOnError = FlutterError.onError;
  final originalPlatformOnError = PlatformDispatcher.instance.onError;
  final originalDebugPrint = debugPrint;

  setUp(() {
    reporter = FakeCrashReporter();
    CrashReporting.instance = reporter;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    FlutterError.onError = originalFlutterOnError;
    PlatformDispatcher.instance.onError = originalPlatformOnError;
    debugPrint = originalDebugPrint;
  });

  test('beklenen hata raporlanmaz', () {
    reportUnexpected(const SoldOutException(remaining: 0), StackTrace.current);
    expect(reporter.errors, isEmpty);
  });

  test('beklenmeyen hata ölümcül olmayan olarak raporlanır', () {
    reportUnexpected(StateError('x'), StackTrace.current, 'checkout');
    expect(reporter.errors, hasLength(1));
    expect(reporter.errors.single.fatal, false);
    expect(reporter.errors.single.reason, 'checkout');
  });

  test('varsayılan no-op: çökmez', () {
    CrashReporting.instance = const NoopCrashReporter();
    expect(() => reportUnexpected(StateError('x')), returnsNormally);
  });

  test('raporlayıcı fırlatsa da uygulama etkilenmez', () {
    CrashReporting.instance = _Throwing();
    expect(() => reportUnexpected(StateError('x')), returnsNormally);
  });

  group('global yakalayıcılar', () {
    test('FlutterError ölümcül değil, asenkron hata ölümcül', () {
      debugPrint = (message, {wrapWidth}) {};
      FlutterError.onError = (_) {};
      installCrashHandlers(reporter);
      FlutterError.onError!(FlutterErrorDetails(exception: StateError('ui')));
      PlatformDispatcher.instance.onError!(
        StateError('async'),
        StackTrace.empty,
      );
      expect(reporter.flutterErrors, hasLength(1));
      expect(reporter.flutterErrors.single.exception, isA<StateError>());
      expect(reporter.errors, hasLength(1));
      expect(reporter.errors.single.fatal, true);
    });

    test('beklenen hatalar iki yakalayıcıdan da elenir', () {
      debugPrint = (message, {wrapWidth}) {};
      FlutterError.onError = (_) {};
      installCrashHandlers(reporter);
      FlutterError.onError!(
        FlutterErrorDetails(exception: const SoldOutException(remaining: 0)),
      );
      PlatformDispatcher.instance.onError!(
        const SoldOutException(remaining: 0),
        StackTrace.empty,
      );
      expect(reporter.flutterErrors, isEmpty);
      expect(reporter.errors, isEmpty);
    });
  });
}

class _Throwing extends NoopCrashReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  }) => throw StateError('rapor patladı');
}
