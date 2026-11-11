import '../../../core/utils/formatters.dart';
import '../../orders/domain/pickup_exception.dart';

/// Teslim doğrulama hatalarının işletmeye gösterilen Türkçe karşılığı.
String pickupErrorMessage(Object error) => switch (error) {
  PickupCodeNotFoundException() => 'Bu kodla bir sipariş bulunamadı.',
  PickupWrongBusinessException() => 'Bu sipariş başka bir işletmeye ait.',
  PickupNotTodayException() => 'Bu sipariş bugün için değil.',
  PickupCancelledException() => 'Bu sipariş iptal edilmiş.',
  AlreadyPickedUpException(pickedUpAt: final at?) =>
    'Bu sipariş saat ${Formatters.timeWithLocative(at)} teslim edildi.',
  AlreadyPickedUpException() => 'Bu sipariş zaten teslim edildi.',
  PickupExpiredException(:final pickupEnd) =>
    'Bu siparişin teslim saati ${Formatters.timeWithLocative(pickupEnd)} '
        'bitti; müşteri gelmedi sayıldı.',
  PickupTooEarlyException() => earlyPickupMessage,
  _ => 'Kod doğrulanamadı. Tekrar dene.',
};

/// Uyarı (hata değil); altında onay butonu gösterilir.
const earlyPickupMessage =
    'Teslim saati henüz başlamadı. Yine de teslim edilsin mi?';
