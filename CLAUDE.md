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
- Ödeme: baştan uygulama içinde; iyzico veya PayTR, pazar yeri / alt üye işyeri
  modeli. 1. aşamada ödeme adımı mock çalışır, gerçek entegrasyon 2. aşamada.
  Apple uygulama içi satın alma KULLANILMAZ (fiziksel ürün, uygulama dışında tüketiliyor).

## Klasör yapısı (feature-first)
```
lib/
  core/        # tema, sabitler, router, supabase client, ortak widget'lar
  features/
    auth/      # data/ domain/ presentation/
    bag/       # paket: Bag modeli, BagCategory, BagRepository (+ mock),
               # bagRepositoryProvider, paket detay ekranı ve ortak paket
               # widget'ları (kategori stili/görseli, kalan etiketi, fiyat etiketi)
    discover/  # keşfet ekranı (harita + liste); kendi modeli yok, bag/'i kullanır
    search/    # arama
    orders/    # siparişler (ActiveOrder vb.), teslim kodu/QR
    favorites/ # favoriler
    business/  # işletme modu: paket ekleme, rezervasyon listesi, QR okuma
    profile/
  main.dart
```
Her feature içinde: `data/` (repository, Supabase çağrıları), `domain/` (modeller),
`presentation/` (ekranlar, widget'lar, provider'lar).
Bir varlığın modeli, repository'si ve repository provider'ı o varlığın
feature'ında durur (ör. paket → `bag/`); diğer feature'lar oradan import eder.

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
| Pasif | `AppColors.inactive` | `#56706C` | Pasif ikon/yazı, seçili olmayan sekme, üstü çizili eski fiyat (okunabilirlik için ikincil yazıyla aynı) |
| Dekoratif çizgi | `AppColors.divider` | `#8AA19D` | Yalnızca ayraç ve dekoratif çizgiler; yazı/ikonda kullanılmaz |
| Açık nane | `AppColors.mintLight` | `#D5ECE9` | İkon kutuları, kategori zemini |
| Açık mercan | `AppColors.coralLight` | `#FCE4E0` | İkon kutuları, kategori zemini |
| Yıldız | `AppColors.star` | `#F59E0B` | Puan yıldızı (dolu, `Icons.star_rounded`) |
| İskelet | `AppColors.skeleton` | `#E3EBEA` | Yükleniyor kutuları |

Kurallar:
- Kodda renk asla doğrudan yazılmaz (`Color(0x...)`, `Colors.xxx` yasak);
  her zaman `AppColors` veya `Theme.of(context)` kullanılır.
- `ColorScheme.fromSeed` sonrası yukarıdaki renkler `copyWith` ile birebir ezilir.
- Kartlar: 12px köşe yuvarlaklığı, gölgesiz (elevation 0).
- Butonlar: dolu nane yeşili, 12px yuvarlak köşe.
- Alt bar: beyaz zemin; seçili sekme `primary`, diğerleri `inactive`.
- Material 3 yüzey tonlaması (`surfaceTint`) kapalı.
- Dokunulabilir alanlar en az 44×44px.

## Tasarımlar
- Tasarımlar `design/` klasöründe durur (ör. `design/kesfet.png`). Yeni ekran
  yaparken önce oradaki görsele bak.
- Ekranın her bileşeni ayrı dosyada: `features/<feature>/presentation/widgets/`.
- Fiyat, mesafe ve saat biçimleri için `core/utils/formatters.dart` kullanılır
  ("60 ₺", "0,4 km", "19:00–20:00").

## Veri modeli (özet)
- users(id, ad, telefon, email, rol)
- businesses(id, owner_id, ad, adres, konum geography(Point), kategori, onayli,
  commission_rate, free_until)
- bags(id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
  kalan_adet, teslim_baslangic, teslim_bitis, tarih)
- orders(id, bag_id, user_id,
  durum[odendi|teslim_edildi|iptal_musteri|iptal_isletme|gelmedi], teslim_kodu,
  odeme_id, commission_rate, olusturma_zamani)
  — `commission_rate`: sipariş anındaki oran (işletmenin güncel oranından kopyalanır)
- reviews(id, order_id, puan, yorum) — `puan` 1-5 (1. aşama), `yorum` 2. aşamada

## İş kuralları
- Paket içeriği sürprizdir; işletme sadece genel açıklama yazar. Bu bilgi
  kullanıcıya detay ekranında açıkça gösterilir.
- Ödeme uygulama içinde yapılır (iyzico veya PayTR pazar yeri / alt üye işyeri
  modeli). Şimdilik ödeme adımı sahte (mock) çalışır, gerçek entegrasyon sonra
  eklenecek.
- Her işletmenin kaydında komisyon oranı (`commission_rate`) ve ücretsiz dönem
  bitiş tarihi (`free_until`) tutulur. İşletmenin katıldığı tarihten itibaren ilk
  ay komisyon %0'dır. Her siparişte o anki komisyon oranı siparişe kaydedilir.
- Sipariş durumları: `odendi`, `teslim_edildi`, `iptal_musteri`, `iptal_isletme`,
  `gelmedi`.
- Müşteri, teslim başlangıcından 2 saat öncesine kadar ücretsiz iptal edebilir;
  iptalde paket tekrar satışa açılır (`kalan_adet` +1).
- İşletme iptal ederse ücret iade edilir. Müşteri gelmezse ücret iade edilmez.
- Rezervasyon, teslim bitişinden 30 dakika öncesine kadar açıktır.
- Bir kullanıcı aynı işletmenin aynı günkü paketlerinden en fazla 2 adet alabilir.
- Detay ekranında alerjen uyarısı bulunur: içerik sürpriz olduğu için alerjisi
  olanlar işletmeye danışmalıdır.
- Teslim: kullanıcı QR kod + 6 haneli kod gösterir, işletme okutur, sistem
  doğrular ve siparişi `teslim_edildi` yapar. Teslimden sonra 1-5 yıldız puan
  istenir.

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
   rezervasyon, uygulama içi ödeme (mock), teslim kodu/QR doğrulama,
   teslim sonrası 1-5 yıldız puanlama.
2. Gerçek iyzico/PayTR entegrasyonu, push bildirimleri, favoriler, yazılı yorum.
3. İşletme istatistikleri, kurtarılan yemek sayacı, kampanyalar.

## Mevcut durum (10.11.2026)
Tamamlananlar:
- Uygulama iskeleti: Riverpod, go_router, "Nane ve mercan" teması (Nunito).
- Alt navigasyon (5 sekme): Keşfet, Ara, Siparişlerim, Favoriler, Profil.
- Keşfet ekranı: konum başlığı, arama kutusu (→ Ara), aktif sipariş kartı
  (→ Siparişlerim), kategori filtresi, "Yakınındaki paketler", "Az önce eklendi";
  yükleniyor / hata / boş durumları.
- Paket detay ekranı (`/bag/:id`, alt barın üzerinde tam ekran): işletme bilgisi,
  teslim saati, adres + yol tarifi (url_launcher), sürpriz/alerjen uyarısı,
  ücretsiz iptal saati, sabit fiyat barı. "Tükendi" ve "Rezervasyon kapandı"
  durumları iş kurallarına göre.
- Veri: `MockBagRepository` (8 Kadıköy işletmesi, 300ms gecikme), favoriler
  (Keşfet ve detay aynı durumu paylaşır), test için `clockProvider`.
- Testler: repository, iş kuralı getter'ları, biçimlendiriciler ve ekran testleri.

Bilinen eksikler:
- Backend yok: Supabase, auth ve gerçek veri eklenmedi; tüm veri mock.
- Ara, Siparişlerim, Favoriler, Profil ekranları boş (yalnızca başlık).
- Favoriler yalnızca bellekte; uygulama kapanınca silinir.
- Konum sabit ("Moda, Kadıköy"); geolocator ve harita (flutter_map) yok.
- İşlevsiz butonlar: konum seçici, bildirimler, paylaş ("Yakında"),
  "Tümünü gör" (şimdilik Ara'ya gider), "Rezerve et ve öde" ("Yakında").
- Kişi başı günlük 2 paket sınırı uygulanmadı (sunucu tarafında RPC ile yapılacak).
- Modeller düz sınıf; freezed/json_serializable henüz kullanılmıyor.
- Metinler kod içinde; ARB dosyalarına taşınmadı.
- Nunito çalışma anında indiriliyor; assets'e gömülmedi. `google_fonts` ^8'de
  sabit (9.x mevcut Flutter sürümüyle derlenmiyor).
- Görünüm ve yol tarifi gerçek cihazda doğrulanmadı.

Sıradaki adım: rezervasyon ve ödeme akışı (mock ödeme, sipariş onayı, QR kodlu
teslim ekranı).

## Kod tarzı
- `flutter analyze` uyarısız olmalı; `dart format` uygulanmış olmalı.
- Widget'lar küçük ve tek sorumluluklu; iş mantığı provider/repository'de.
- Yeni özellik eklerken ilgili repository için test yaz.
