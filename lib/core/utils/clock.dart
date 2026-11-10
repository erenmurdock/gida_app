import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Şu anki zaman. Testlerde sabit bir saatle ezilebilsin diye provider'dır.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Dakikada bir güncellenen "şu an" (geri sayımlar için). [clockProvider]'ı
/// okur; testlerde o ezilince bu da sabit kalır.
final minuteClockProvider = NotifierProvider<MinuteClock, DateTime>(
  MinuteClock.new,
);

class MinuteClock extends Notifier<DateTime> {
  @override
  DateTime build() {
    final clock = ref.watch(clockProvider);
    final timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => state = clock(),
    );
    ref.onDispose(timer.cancel);
    return clock();
  }
}
