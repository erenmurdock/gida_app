import 'order.dart';

/// Teslim doğrulamasının reddedilme nedenleri. Supabase'de `verify_pickup`
/// RPC'sinin döndürdüğü hata kodlarından üretilir.
sealed class PickupException implements Exception {
  const PickupException();
}

/// QR biçimi bozuk, kod yanlış veya bu kodla sipariş yok.
final class PickupCodeNotFoundException extends PickupException {
  const PickupCodeNotFoundException();
}

/// Sipariş başka bir işletmenin.
final class PickupWrongBusinessException extends PickupException {
  const PickupWrongBusinessException();
}

/// Siparişin teslim günü bugün değil.
final class PickupNotTodayException extends PickupException {
  const PickupNotTodayException();
}

/// Sipariş müşteri veya işletme tarafından iptal edilmiş.
final class PickupCancelledException extends PickupException {
  const PickupCancelledException();
}

/// Sipariş zaten teslim edilmiş.
final class AlreadyPickedUpException extends PickupException {
  const AlreadyPickedUpException({required this.pickedUpAt});

  /// Teslim zamanı (bilinmiyorsa `null`).
  final DateTime? pickedUpAt;
}

/// Teslim saati geçti; sipariş `gelmedi` sayılıyor.
final class PickupExpiredException extends PickupException {
  const PickupExpiredException({required this.pickupEnd});

  final DateTime pickupEnd;
}

/// Hata değil, uyarı: teslim saati henüz başlamadı. İşletme onaylarsa
/// doğrulama `allowEarly: true` ile tekrarlanır.
final class PickupTooEarlyException extends PickupException {
  const PickupTooEarlyException({required this.order});

  final Order order;
}
