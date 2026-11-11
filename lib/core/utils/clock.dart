import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'turkey_time.dart';

/// Şu anki zaman, Türkiye saatiyle (bkz. `turkey_time.dart`). Testlerde sabit
/// bir saatle ezilebilsin diye provider'dır. Uygulamada `DateTime.now()`
/// doğrudan kullanılmaz.
final clockProvider = Provider<DateTime Function()>((ref) => turkeyNow);

/// Dakikada bir güncellenen "şu an" (geri sayımlar ve paket durumları için).
/// [clockProvider]'ı okur; testlerde o ezilince bu da sabit kalır.
///
/// Ekranda zamana bağlı durum gösteren widget'lar (Yayında / Rezervasyon
/// kapandı / Bitti gibi) `clockProvider` yerine bunu izlemeli; yoksa ekran
/// açık kaldıkça durum değişmez.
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

/// Bugünün tarihi (saat 00:00). Yalnızca gün değişince güncellenir.
///
/// "Bugünkü" veriyi (paketler, siparişler) çeken provider'lar bunu izler;
/// böylece uygulama gece açık kalırsa veya emülatör anlık görüntüden geri
/// yüklenirse dünkü veri önbellekte kalmaz.
final currentDayProvider = Provider<DateTime>(
  (ref) => ref.watch(
    minuteClockProvider.select((now) => DateTime(now.year, now.month, now.day)),
  ),
);
