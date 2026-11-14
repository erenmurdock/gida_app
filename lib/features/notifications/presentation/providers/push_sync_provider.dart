import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import 'notification_providers.dart';

/// Açılışta (oturum hatırlanıyorsa) ve her girişte push token'ını senkronlar:
/// izin verilmişse sunucuya yazar (`son_gorulme` tazelensin), verilmemişse
/// sunucudan siler. Push yoksa (mock, iOS, test) no-op. `GidaApp` izler.
final pushSyncProvider = Provider<void>((ref) {
  final registration = ref.watch(pushRegistrationProvider);
  if (ref.read(authUserProvider) != null) unawaited(registration.sync());
  ref.listen(authUserProvider, (_, user) {
    if (user != null) unawaited(registration.sync());
  });
});
