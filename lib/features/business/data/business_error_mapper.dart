import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/application_exception.dart';
import '../domain/bag_write_exception.dart';
import '../domain/business_earnings.dart';

/// Paket yazma / işletme RPC'sinin hatası → istemci hata türü (CLAUDE.md
/// "İşletme RPC'leri" hata tablosu). Eşlenmeyen kodlar (GB001 oturum yok,
/// 22023 geçersiz parametre, ağ) için `null`; çağıran hatayı olduğu gibi
/// yeniden fırlatır. `42501`: RLS reddi (üye değil ya da işletme onaylı
/// değilken insert) — kimin hatası olduğu sunucudan ayırt edilemez, üyelik
/// mesajı verilir. Saf fonksiyon.
BagWriteException? bagWriteExceptionFromPostgrest(PostgrestException e) =>
    switch (e.code) {
      'GB002' || '42501' => const NotBusinessMemberException(),
      'GB008' => const BusinessNotApprovedException(),
      'GB009' => const BagDayException(),
      'GB010' => const BagEndInPastException(),
      'GB011' => const BagLockedAfterSaleException(),
      'GB012' => const BagNotFoundForBusinessException(),
      _ => null,
    };

/// `apply_business` hatası: GB005 (`detail.alan`) → [ApplicationFieldException],
/// GB006 (`detail.neden`) → [ApplicationPendingException] /
/// [ApplicationRateLimitException]. Bilinmeyen alan/neden, `detail` eksik ya da
/// diğer kodlar (GB001, 22023, ağ) için `null`; çağıran olduğu gibi yeniden
/// fırlatır. `detail` JSON metni ya da çözülmüş harita olabilir. Saf fonksiyon.
ApplicationException? applicationExceptionFromPostgrest(PostgrestException e) {
  switch (e.code) {
    case 'GB005':
      final field = ApplicationField.fromDb(_detailText(e.details, 'alan'));
      return field == null ? null : ApplicationFieldException(field);
    case 'GB006':
      return switch (_detailText(e.details, 'neden')) {
        'bekleyen' => const ApplicationPendingException(),
        'sinir' => const ApplicationRateLimitException(),
        _ => null,
      };
    default:
      return null;
  }
}

String? _detailText(Object? details, String key) {
  try {
    final decoded = details is String ? jsonDecode(details) : details;
    final value = decoded is Map ? decoded[key] : null;
    return value is String ? value : null;
  } on FormatException {
    return null;
  }
}

/// `business_earnings` hatası: GB003 (yalnızca sahip) → özel istisna.
Object earningsErrorFrom(PostgrestException e) =>
    e.code == 'GB003' ? const EarningsForbiddenException() : e;
