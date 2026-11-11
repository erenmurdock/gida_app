import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Uygulamanın modu: müşteri veya bir işletmenin işletme modu.
class AppMode {
  const AppMode.customer() : businessId = null;

  const AppMode.business(String this.businessId);

  /// İşletme modundaki işletme; müşteri modunda `null`.
  final String? businessId;

  bool get isBusiness => businessId != null;

  @override
  bool operator ==(Object other) =>
      other is AppMode && other.businessId == businessId;

  @override
  int get hashCode => businessId.hashCode;
}

/// Şimdilik yalnızca bellekte; uygulama açılışta müşteri modunda başlar.
/// Router bu provider'a göre `/business` dalına veya müşteri sekmelerine
/// yönlendirir.
final appModeProvider = NotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);

class AppModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() => const AppMode.customer();

  void switchToBusiness(String businessId) =>
      state = AppMode.business(businessId);

  void switchToCustomer() => state = const AppMode.customer();
}
