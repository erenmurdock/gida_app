import 'package:supabase_flutter/supabase_flutter.dart';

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

/// `business_earnings` hatası: GB003 (yalnızca sahip) → özel istisna.
Object earningsErrorFrom(PostgrestException e) =>
    e.code == 'GB003' ? const EarningsForbiddenException() : e;
