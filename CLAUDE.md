# Proje: Gıda israfını önleyen pazar yeri uygulaması (Türkiye)

## Ürün özeti
Restoran, fırın, pastane ve marketlerin gün sonunda satamadığı ama tüketilebilir
ürünleri "sürpriz paket" olarak indirimli sattığı mobil uygulama. Kullanıcı
yakındaki işletmeleri görür, paketi rezerve eder/öder, belirlenen saat aralığında
işletmeye gidip teslim kodu veya QR ile teslim alır. Gelir modeli: işletmeden komisyon.

Kullanıcı rolleri: `musteri`, `isletme`, `admin`.
İşletme paneli aynı Flutter uygulaması içinde "işletme modu" olarak çalışır.

## Teknoloji
- Flutter (iOS + Android), Dart null-safety
- State management: Riverpod
- Navigasyon: go_router
- Backend: Supabase (PostgreSQL + PostGIS, Auth, Storage, Realtime)
- Harita: flutter_map (OpenStreetMap) — Google Maps yerine maliyet nedeniyle
- Konum: geolocator
- QR: qr_flutter (üretme), mobile_scanner (okuma)
- Modeller: freezed + json_serializable
- Ödeme (2. aşama): iyzico veya PayTR, pazar yeri / alt üye işyeri modeli.
  Apple uygulama içi satın alma KULLANILMAZ (fiziksel ürün, uygulama dışında tüketiliyor).

## Klasör yapısı (feature-first)
```
lib/
  core/        # tema, sabitler, router, supabase client, ortak widget'lar
  features/
    auth/      # data/ domain/ presentation/
    discover/  # harita + liste, yakındaki işletmeler
    bag/       # paket detayı
    orders/    # rezervasyonlar, teslim kodu/QR
    business/  # işletme modu: paket ekleme, rezervasyon listesi, QR okuma
    profile/
  main.dart
```
Her feature içinde: `data/` (repository, Supabase çağrıları), `domain/` (modeller),
`presentation/` (ekranlar, widget'lar, provider'lar).

## Tema ("Nane ve mercan", şimdilik yalnızca açık tema)
Tanımlar: `lib/core/theme/app_colors.dart` (renk sabitleri) ve
`lib/core/theme/app_theme.dart` (Material 3 `ThemeData`). Font: **Nunito** (`google_fonts`).

| Rol | Sabit | Renk | Kullanım |
|---|---|---|---|
| Ana renk | `AppColors.primary` | `#0F766E` | Butonlar, seçili sekme, linkler |
| Ana renk üstü yazı | `AppColors.onPrimary` | `#FFFFFF` | Dolu buton yazısı |
| Vurgu (mercan) | `AppColors.secondary` | `#FF6B5B` | İndirimli fiyat etiketi, dikkat çeken öğeler |
| Mercan üstü yazı | `AppColors.onSecondary` | `#4A0F08` | Mercan zemin üzerindeki yazı |
| Arka plan | `AppColors.background` | `#F3F8F7` | Scaffold / AppBar zemini |
| Yüzey | `AppColors.surface` | `#FFFFFF` | Kartlar, alt navigasyon barı |
| Ana yazı | `AppColors.textPrimary` | `#13302D` | Başlık ve gövde metni |
| İkincil yazı | `AppColors.textSecondary` | `#56706C` | Açıklama, yardımcı metin |
| Pasif | `AppColors.inactive` | `#8AA19D` | Pasif ikon, seçili olmayan sekme, üstü çizili eski fiyat |

Kurallar:
- Kodda renk asla doğrudan yazılmaz (`Color(0x...)`, `Colors.xxx` yasak);
  her zaman `AppColors` veya `Theme.of(context)` kullanılır.
- `ColorScheme.fromSeed` sonrası yukarıdaki renkler `copyWith` ile birebir ezilir.
- Kartlar: 12px köşe yuvarlaklığı, gölgesiz (elevation 0).
- Butonlar: dolu nane yeşili, 12px yuvarlak köşe.
- Alt bar: beyaz zemin; seçili sekme `primary`, diğerleri `inactive`.
- Material 3 yüzey tonlaması (`surfaceTint`) kapalı.

## Veri modeli (özet)
- users(id, ad, telefon, email, rol)
- businesses(id, owner_id, ad, adres, konum geography(Point), kategori, onayli)
- bags(id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
  kalan_adet, teslim_baslangic, teslim_bitis, tarih)
- orders(id, bag_id, user_id, durum[odendi|teslim_edildi|iptal], teslim_kodu,
  odeme_id, olusturma_zamani)
- reviews(id, order_id, puan, yorum)

## Kritik kurallar
- `kalan_adet` düşürme işlemi atomik olmalı: Supabase RPC (PostgreSQL fonksiyonu)
  içinde `UPDATE bags SET kalan_adet = kalan_adet - 1 WHERE id = $1 AND kalan_adet > 0`
  ve etkilenen satır sayısını kontrol et. Asla istemci tarafında hesaplama yapma.
- Row Level Security (RLS) tüm tablolarda açık olmalı. İşletme yalnızca kendi
  paketlerini/rezervasyonlarını görebilir.
- Yakınlık sorguları PostGIS `ST_DWithin` ile, RPC fonksiyonu üzerinden.
- Fiyatlar TRY, `numeric(10,2)`; arayüzde `intl` ile Türkçe format.
- Arayüz dili Türkçe. Metinleri sonradan çeviriye uygun tut (ARB dosyaları).
- KVKK: konum ve telefon kişisel veri; gereksiz veri toplama, hesap silme
  özelliği zorunlu (Apple şartı).

## Geliştirme aşamaları
1. Auth (telefon/SMS veya e-posta), keşfet (harita+liste), paket detayı,
   rezervasyon, teslim kodu/QR doğrulama. Ödeme: "teslimde öde".
2. Online ödeme, push bildirimleri, favoriler, puanlama.
3. İşletme istatistikleri, kurtarılan yemek sayacı, kampanyalar.

## Kod tarzı
- `flutter analyze` uyarısız olmalı; `dart format` uygulanmış olmalı.
- Widget'lar küçük ve tek sorumluluklu; iş mantığı provider/repository'de.
- Yeni özellik eklerken ilgili repository için test yaz.
