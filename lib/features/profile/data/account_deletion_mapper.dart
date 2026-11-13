import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/account_deletion_exception.dart';

/// `delete-account` yanıtını (`{code, message, detail}`) Türkçe mesajlı
/// istisnaya çevirir. GC002 → `activeOrders` (`detail.aktif_siparis`), GC003 →
/// `ownsBusiness` (`detail.isletme_sayisi`); GC001 ve bilinmeyen her şey genel
/// hata. Saf: ağa dokunmaz.
AccountDeletionException accountDeletionExceptionFromFunction(
  FunctionException error,
) {
  final body = _asMap(error.details);
  final detail = _asMap(body?['detail']);
  return switch (body?['code']) {
    'GC002' => AccountDeletionException(
      AccountDeletionKind.activeOrders,
      count: _count(detail?['aktif_siparis']),
    ),
    'GC003' => AccountDeletionException(
      AccountDeletionKind.ownsBusiness,
      count: _count(detail?['isletme_sayisi']),
    ),
    _ => const AccountDeletionException(AccountDeletionKind.failed),
  };
}

/// Harita ya da JSON metni; başka her şey `null`.
Map<String, dynamic>? _asMap(Object? value) {
  if (value is Map) return value.cast<String, dynamic>();
  if (value is String) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } on FormatException {
      return null;
    }
  }
  return null;
}

int _count(Object? value) => value is num ? value.toInt() : 0;
