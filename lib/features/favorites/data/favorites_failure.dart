import 'package:supabase_flutter/supabase_flutter.dart';

/// Favori işlemi başarısız oldu; [message] kullanıcıya olduğu gibi gösterilir.
class FavoritesFailure implements Exception {
  const FavoritesFailure(this.message);

  final String message;

  @override
  String toString() => 'FavoritesFailure: $message';
}

const _notAvailable = 'Bu işletme şu an favorilere eklenemiyor.';

/// PostgREST hatası → anlaşılır Türkçe mesaj. Saf fonksiyon.
FavoritesFailure favoritesFailureFromPostgrest(PostgrestException e) =>
    switch (e.code) {
      // RLS: onaylı olmayan işletme (insert politikası) veya yetki yok.
      '42501' => const FavoritesFailure(_notAvailable),
      // FK: işletme yok; 22P02: id uuid değil.
      '23503' || '22P02' => const FavoritesFailure('İşletme bulunamadı.'),
      _ => const FavoritesFailure(
        'Favoriler güncellenemedi. Bağlantını kontrol edip tekrar dene.',
      ),
    };
