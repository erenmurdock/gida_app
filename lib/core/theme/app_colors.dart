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

  /// Pasif ikon ve pasif yazı (seçili olmayan sekme, üstü çizili eski fiyat).
  /// Okunabilirlik için ikincil yazı rengiyle aynıdır.
  static const inactive = textSecondary;

  /// Yalnızca dekoratif çizgiler ve ayraçlar için.
  static const divider = Color(0xFF8AA19D);

  /// Açık nane: ikon kutuları, kategori zeminleri.
  static const mintLight = Color(0xFFD5ECE9);

  /// Açık mercan: ikon kutuları, kategori zeminleri.
  static const coralLight = Color(0xFFFCE4E0);

  /// Puan yıldızı (turuncu).
  static const star = Color(0xFFF59E0B);

  /// Tehlike/iptal (kırmızı): iptal butonu, hata mesajları.
  static const danger = Color(0xFFB42318);

  /// Açık gri-yeşil: sekme seçici zemini, nötr ("İptal edildi") etiket.
  /// Üzerindeki ikincil yazı 4,5:1 kontrastı sağlar.
  static const neutralLight = Color(0xFFE9EEED);

  /// Haritada kullanıcının konumu (mavi nokta).
  static const userLocation = Color(0xFF2563EB);

  /// İskelet (yükleniyor) kutuları.
  static const skeleton = Color(0xFFE3EBEA);

  /// Şeffaf (Material 3 yüzey tonlamasını kapatmak için).
  static const transparent = Color(0x00000000);
}
