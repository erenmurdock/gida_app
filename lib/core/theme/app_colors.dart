import 'package:flutter/material.dart';

/// "Nane ve mercan" teması renk paleti.
///
/// Uygulamada renkler yalnızca buradan veya `Theme.of(context)` üzerinden
/// kullanılır; başka hiçbir yerde doğrudan renk kodu yazılmaz.
abstract final class AppColors {
  /// Ana renk (nane yeşili): butonlar, seçili sekme, linkler.
  static const primary = Color(0xFF0F766E);

  /// Ana rengin üzerindeki yazı/ikon rengi.
  static const onPrimary = Color(0xFFFFFFFF);

  /// Vurgu rengi (mercan): indirimli fiyat etiketleri, dikkat çeken öğeler.
  static const secondary = Color(0xFFFF6B5B);

  /// Mercan üzerindeki yazı rengi.
  static const onSecondary = Color(0xFF4A0F08);

  /// Sayfa arka planı.
  static const background = Color(0xFFF3F8F7);

  /// Kartlar ve alt navigasyon barı.
  static const surface = Color(0xFFFFFFFF);

  /// Ana yazı rengi.
  static const textPrimary = Color(0xFF13302D);

  /// İkincil yazı rengi.
  static const textSecondary = Color(0xFF56706C);

  /// Pasif ikonlar ve üstü çizili eski fiyat.
  static const inactive = Color(0xFF8AA19D);

  /// Şeffaf (Material 3 yüzey tonlamasını kapatmak için).
  static const transparent = Color(0x00000000);
}
