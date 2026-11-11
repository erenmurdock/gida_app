/// Müşterinin teslimde gösterdiği QR kodun içeriği:
/// `gidaapp:order:<orderId>:<pickupCode>`.
///
/// QR yalnızca siparişi bulmaya yarar; geçerliliğine istemci karar vermez.
/// GERÇEK SİSTEMDE işletmenin okuttuğu içerik olduğu gibi Supabase
/// `verify_pickup` RPC'sine gönderilir; sipariş, kod, işletme üyeliği ve
/// teslim günü orada (tek transaction'da) doğrulanır.
abstract final class PickupQr {
  static const prefix = 'gidaapp:order:';

  static String encode(String orderId, String pickupCode) =>
      '$prefix$orderId:$pickupCode';

  /// Biçim uymuyorsa `null`. Sipariş id'si `:` içermez (UUID), kod 6 rakam.
  static ({String orderId, String pickupCode})? parse(String payload) {
    final text = payload.trim();
    if (!text.startsWith(prefix)) return null;
    final rest = text.substring(prefix.length);
    final separator = rest.lastIndexOf(':');
    if (separator <= 0) return null;
    final orderId = rest.substring(0, separator);
    final pickupCode = rest.substring(separator + 1);
    if (orderId.contains(':') || !isPickupCode(pickupCode)) return null;
    return (orderId: orderId, pickupCode: pickupCode);
  }

  /// Tam 6 rakam.
  static bool isPickupCode(String code) => RegExp(r'^\d{6}$').hasMatch(code);
}

/// İşletmenin teslimde girdiği bilgi: okutulan QR içeriği veya elle girilen
/// 6 haneli kod.
sealed class PickupInput {
  const PickupInput();
}

final class QrPickupInput extends PickupInput {
  const QrPickupInput(this.payload);

  final String payload;
}

final class CodePickupInput extends PickupInput {
  const CodePickupInput(this.code);

  final String code;
}
