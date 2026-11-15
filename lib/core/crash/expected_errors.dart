import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/domain/auth_failure.dart';
import '../../features/business/data/business_bag_repository.dart';
import '../../features/business/domain/application_exception.dart';
import '../../features/business/domain/bag_write_exception.dart';
import '../../features/business/domain/business_earnings.dart';
import '../../features/favorites/data/favorites_failure.dart';
import '../../features/notifications/domain/push_exception.dart';
import '../../features/orders/domain/order_exception.dart';
import '../../features/orders/domain/payment.dart';
import '../../features/orders/domain/pickup_exception.dart';
import '../../features/profile/data/supabase_notification_settings_repository.dart';
import '../../features/profile/domain/account_deletion_exception.dart';

/// Oturum/yetki ile ilgili beklenen sunucu kodları (GA001/GB001/GD001 oturum
/// yok, 42501 yetki yok). GA007 ve 22023 programlama hatasıdır: RAPORLANIR.
const _expectedPostgrestCodes = {'GA001', 'GB001', 'GD001', '42501'};

/// Hata, uygulamanın zaten kullanıcıya mesajla gösterdiği/beklediği türden mi
/// (ağ, iş kuralı, oturum)? Öyleyse Crashlytics'e GİTMEZ.
bool isExpectedError(Object error) {
  if (error is AuthFailure ||
      error is OrderException ||
      error is PickupException ||
      error is BagWriteException ||
      error is BagDraftException ||
      error is ApplicationException ||
      error is AccountDeletionException ||
      error is EarningsForbiddenException ||
      error is FavoritesFailure ||
      error is NotificationSettingsFailure ||
      error is PaymentException ||
      error is PushException) {
    return true;
  }
  // Ağ: bağlantı yok, zaman aşımı, TLS, supabase auth'un yeniden denenebilir
  // ağ hatası. `http.ClientException` dev bağımlılığı olduğundan adıyla
  // tanınır (SocketException'ı sarmalar).
  if (error is IOException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException ||
      error.runtimeType.toString() == 'ClientException') {
    return true;
  }
  if (error is PostgrestException) {
    return _expectedPostgrestCodes.contains(error.code);
  }
  if (error is FunctionException) {
    return error.status == 401 || error.status == 409;
  }
  return false;
}
