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
| Tehlike | `AppColors.danger` | `#B42318` | İptal butonu, hata mesajları, "Teslim alınmadı" etiketi |
| Nötr açık | `AppColors.neutralLight` | `#E9EEED` | Sekme seçici zemini, "İptal edildi" etiketi |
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
  commission_rate, free_until) — puan ve değerlendirme sayısı `reviews`'tan
  hesaplanır (görünüm / RPC)
- favorites(user_id, business_id, bildirim bool default true) — favoriler
  paket değil İŞLETME bazlıdır; birincil anahtar (user_id, business_id).
  `bildirim`: işletmenin paketi çıkınca push gönderilsin mi
- bags(id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
  kalan_adet, teslim_baslangic, teslim_bitis, tarih)
- orders(id, bag_id, user_id,
  durum[odendi|teslim_edildi|iptal_musteri|iptal_isletme|gelmedi], teslim_kodu,
  odeme_id, commission_rate, olusturma_zamani)
  — `commission_rate`: sipariş anındaki oran (işletmenin güncel oranından kopyalanır)
- reviews(id, order_id, puan, yorum) — `puan` 1-5 (1. aşama), `yorum` 2. aşamada

İstemci modelleri: `Business` (`business/domain`), `Bag` (`bag/domain`;
`businessId` ile işletmeye bağlı, liste/detay için işletme adı, kategori,
adres, konum, puan ve mesafeyi de taşır — yakınlık RPC'si birleştirip döndürür),
`Order` (`orders/domain`), `FavoriteBusiness` (`favorites/domain`, ekran modeli).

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

## Mevcut durum (11.11.2026)
Tamamlananlar:
- Uygulama iskeleti: Riverpod, go_router, "Nane ve mercan" teması (Nunito).
- Alt navigasyon (5 sekme): Keşfet, Ara, Siparişlerim, Favoriler, Profil.
- Keşfet ekranı: konum başlığı, arama kutusu (→ Ara), aktif sipariş kartı
  (en yakın teslim saatli aktif sipariş → `/order/:id`; yoksa gizli),
  kategori filtresi, "Yakınındaki paketler", "Az önce eklendi";
  yükleniyor / hata / boş durumları.
- Paket detay ekranı (`/bag/:id`, alt barın üzerinde tam ekran): işletme bilgisi,
  teslim saati, adres + yol tarifi (url_launcher), sürpriz/alerjen uyarısı,
  ücretsiz iptal saati, sabit fiyat barı. "Tükendi" ve "Rezervasyon kapandı"
  durumları iş kurallarına göre.
- Rezervasyon ve ödeme akışı (mock):
  - Ödeme özeti alt paneli (`orders/presentation/checkout_sheet.dart`): adet
    seçici (1..min(2, kalan)), kayıtlı kart, fiyat dökümü, iptal notu,
    "X ₺ öde". Hata olursa panel açık kalır, Türkçe mesaj gösterilir
    (`order_error_message.dart`).
  - `OrderActions.checkout`: önce ödeme, sonra sipariş; sipariş oluşamazsa
    ödeme iade edilir (`PaymentService.refund`).
  - Sipariş onayı (`/order/:id`, alt barın üzerinde): QR (qr_flutter, içerik
    `{orderId, pickupCode}` JSON), 6 haneli teslim kodu, teslim/adres kartı,
    "Siparişlerime git", onay diyaloglu iptal (süre geçtiyse yalnızca not).
- Veri: `mockBusinesses` (`business/data`, 9 Kadıköy işletmesi; "Kadıköy
  Simitçisi"nin bugün paketi yok), `MockBagRepository` (9 paket, işletme
  bilgileri `mockBusinesses`'tan; Moda Fırını'nın 2 paketi var; mesafe
  `GeoPoint.moda`'dan haversine ile; 300ms gecikme, kalan adet bellekte;
  `tryReserve`/`release`), `MockBusinessRepository`, `MockOrderRepository` (bellekte; tükendi,
  rezervasyon süresi, işletme başı günlük 2 paket sınırı, iptal süresi
  kontrolleri ve `OrderException` alt türleri), `MockPaymentService` (1,5 sn,
  "Kart •••• 4242"). `Bag` ve `Order` `businessId` taşır (günlük sınır ve
  favoriler işletme bazlı). Test için `clockProvider`. `nearbyBagsProvider`
  `bag/presentation/providers` altında (Keşfet, Siparişler, Favoriler ortak).
  Testlerde `mockBagRepositoryProvider` ezilir; sipariş mock'u da onu kullanır.
- Siparişlerim sekmesi (`orders/presentation/orders_screen.dart`):
  "Aktif (n)" / "Geçmiş" seçici.
  - Aktif: teslim şeridi + dakikada bir güncellenen geri sayım
    (`minuteClockProvider`), teslim kodu, "QR'ı göster" (→ `/order/:id`),
    boş durum ("Paketleri keşfet" → Keşfet).
  - Geçmiş: tasarruf özeti (yalnızca teslim alınanlar), durum etiketleri,
    iptallerde "X ₺ iade edildi", puansız teslimlerde 5 yıldızla puanlama.
  - Sipariş sayfasındaki kapat butonu artık geri döner (yığın boşsa Keşfet).
- `Order`: `category`, `rating` (1-5, `null` = puanlanmadı).
  `OrderRepository.rateOrder` yalnızca teslim alınmış ve puansız siparişe izin
  verir. `MockOrderRepository` başlangıçta son 2 haftadan 5 geçmiş sipariş
  içerir (`seedHistory: false` ile kapatılır).
- GEÇİCİ (TODO isletme-modu): debug modunda aktif sipariş kartına uzun basınca
  sipariş `teslimEdildi` olur (`OrderActions.debugMarkPickedUp`). İşletme QR
  okuma gelince kaldırılacak.
- Favoriler sekmesi (`favorites/presentation/favorites_screen.dart`):
  İŞLETME bazlı. `favoritesProvider` (işletme id → bildirim açık mı; iyimser
  güncelleme), açılışta `GidaApp` içinde yüklenir. Keşfet kartı, detay ve
  Favoriler'deki kalpler aynı durumu paylaşır (aynı işletmenin tüm paketleri).
  Kart: kategori kutusu (paket yoksa gri), puan · kategori · mesafe, kalp
  (çıkar + "Geri al" SnackBar). Alt kutu: "Bugün X paket var" / "Son 1 paket"
  + saat + fiyat (dokununca en yakın teslim saatli paketin detayı);
  "Bugünkü paketler tükendi" (kart soluk); "Bugün paket yok" + bildirim
  anahtarı (kesik çizgili, dokunulmaz). Sıralama: paketi olanlar (teslim
  saatine göre) → tükenenler → paketsizler. Boş durum → "Paketleri keşfet".
- Ara sekmesi (`search/presentation/search_screen.dart`; tasarım
  `design/ara_liste.png`, `design/ara_harita.png`): tek durum nesnesi
  `SearchFilters` (`searchFiltersProvider`); arama kutusu 300ms debounce,
  kendiliğinden odaklanmaz, × ile temizlenir. Boşken "Ne arıyorsun?" kategori
  kutuları. Hızlı çipler (Şimdi alınabilir, 2 km içinde, 100 ₺ altı, Vegan),
  filtre paneli (kategori, en yüksek fiyat, en fazla mesafe, beslenme
  etiketleri, sıralama; canlı "X paketi göster", rozette aktif filtre sayısı).
  Sonuç listesi (aranan kelime kalın) veya harita (flutter_map + OSM karoları,
  fiyat işaretçileri, aynı noktadakiler yan yana, seçilince özet kart,
  "Konumuma git", OSM atfı). Sonuç yoksa "Filtreleri temizle". Süzme yan
  etkisiz `searchBags` (`search/domain/bag_search.dart`): yalnızca rezerve
  edilebilir paketler; Türkçe büyük/küçük harf ve aksan katlama
  `core/utils/turkish_text.dart`. `Bag.tags` (`BagTags`: vegan, vejetaryen,
  glutensiz).
- Konum iki katmanlı:
  - `core/location/`: `LocationService` (geolocator; izin yoksa/servis
    kapalıysa/hata olursa `null`) ve `deviceLocationProvider` (cihaz konumu,
    alınamadıysa `null`). Mesafe hesabında doğrudan kullanılmaz.
  - `profile/presentation/providers/location_preference_providers.dart`:
    `locationPreferenceProvider` ("Mevcut konumum" (varsayılan) veya
    `District.all`: Moda, Kadıköy merkez, Yeldeğirmeni, Fenerbahçe, Göztepe;
    model `profile/domain/location_preference.dart`), `activeLocationProvider`
    (semt → onun koordinatı; değilse cihaz konumu, o da yoksa Moda),
    `locationLabelProvider` (Keşfet başlığı ve Profil'deki ad) ve
    `distanceKmProvider`. Keşfet, Ara (liste + harita), Favoriler ve detaydaki
    mesafe/sıralama bunları kullanır. Cihaz konumu yalnızca "Mevcut konumum"
    seçiliyken istenir; açılışta `GidaApp` `activeLocationProvider`'ı dinler.
    Haritada "Konumuma git" cihaz konumu alınırsa "Mevcut konumum"a geçer.
  - Mesafe modelde tutulmuyor. Android/iOS konum ve internet izin metinleri
    var.
- Profil sekmesi (`profile/presentation/profile_screen.dart`, tasarım
  `design/profil.png`): avatar (baş harfler, `initialsOf`), ad soyad,
  `Formatters.memberSince` ("Ekim 2026'dan beri üye"; ek yılın okunuşuna
  göre), düzenle butonu; etki kartları ("X paket kurtardın", "Y ₺ tasarruf
  ettin"; Siparişlerim > Geçmiş ile aynı `OrderHistorySummary`); "İşletme
  sahibi misin?" kartı (→ `/isletme`, "İşletme modu yakında"); "Hesap" ve
  "Destek ve yasal" grupları (`SettingsGroup`/`SettingsTile`, satır ≥ 50px);
  "Çıkış yap" (onay diyaloğu → şimdilik yalnızca SnackBar). Hesap silinince
  "Oturum açık değil" durumu.
  - Alt sayfalar (kök navigator'da, alt barın üzerinde; `SubpageScaffold`,
    geri butonu yığın boşsa Profil'e gider): `/profil/bilgiler` (form +
    doğrulama `ProfileValidators`: ad boş olamaz, e-posta biçimi, Türkiye cep
    telefonu → "+90 5xx xxx xx xx"; en altta "Hesabımı sil" → silinecekleri
    anlatan onay → `deleteAccount`), `/profil/odeme` (kayıtlı kart, "Kart
    ekle" → "Yakında"), `/profil/konum` (Keşfet başlığındaki konum da buraya
    açar), `/profil/bildirimler` (3 anahtar, iyimser kayıt), `/profil/yardim`
    (SSS, `profile/domain/faq.dart`, iş kurallarından), `/profil/yasal`
    (taslak uyarılı yer tutucu, `profile/domain/legal_text.dart`).
  - Veri: `AppUser`, `UserRepository` (`getCurrentUser`, `updateProfile`,
    `deleteAccount`, `signOut`) + `MockUserRepository` (Deniz Kaya, üyelik
    3 Ekim 2026), `currentUserProvider` (oturum yoksa `null`);
    `NotificationSettings` (`favoriteNewBag` ve `pickupReminder` açık,
    `campaigns` kapalı) + `MockNotificationSettingsRepository`,
    `notificationSettingsProvider`. Supabase Auth'a geçişte yalnızca
    `userRepositoryProvider` / `notificationSettingsRepositoryProvider`
    değişir (eşleme `user_repository.dart` yorumunda).
- Ortak onay diyaloğu `core/widgets/confirm_dialog.dart` (`showConfirmDialog`);
  Türkçe büyük harf `TurkishText.upper`.
- Ortak boş durum bileşeni `core/widgets/empty_state.dart` (`message`
  isteğe bağlı); `GeoPoint` `core/utils/geo.dart`.
- Tarih biçimi `Formatters.orderDate` ("Bugün", "Dün", "3 Kasım"); Türkçe ay
  adları için `main` `initializeDateFormatting('tr_TR')` çağırır.
- Testler: repository'ler, sipariş iş kuralları, `OrderActions` (iade),
  puanlama, favoriler (işletme bazlı kalp, sıralama, geri al, boş durum), geri sayım/tarih biçimleri, tasarruf hesabı, biçimlendiriciler,
  ekran testleri (boş durumlar dahil) ve uçtan uca rezervasyon/iptal akışı,
  arama/filtre/sıralama (`bag_search_test`), Türkçe metin katlama ve Ara
  ekranı (liste, filtre paneli, harita), profil (baş harfler, üyelik tarihi
  ve eki, form doğrulamaları, kullanıcı/bildirim repository'leri, konum
  tercihi, konum seçiminin Keşfet mesafesini değiştirmesi, hesap silme onayı,
  çıkış, alt sayfalar). 147 test; tüm paket birlikte ~15-60 sn'de geçiyor.
  Test kuralları:
  - `flutter test` her zaman `timeout 300 flutter test` ile çalıştırılır.
  - Harita testlerinde `mapTilesEnabledProvider` `false` ile ezilir (karo
    isteği yok); `locationServiceProvider` sahte servisle ezilir.
    `test/flutter_test_config.dart` geolocator kanalını "servis kapalı" diye
    yanıtlar.
  - Her test kendi `ProviderScope`'unu ve mock repository'lerini kurar;
    testler arası paylaşılan durum yoktur.
  - `pumpAndSettle` yalnızca sonsuz animasyon yokken; mock gecikmeleri için
    önce `pump(Duration)`. Uzun listelerde ekran dışı öğeler kurulmaz:
    `ensureVisible` yerine `scrollUntilVisible`.
  - (11.11.2026) "Testler birlikte donuyor" sorunu yeniden üretilemedi;
    kod tarafında neden bulunmadı, en olası neden o sıradaki dolu disktir
    (test derleme çıktıları yazılamıyordu).

Bilinen eksikler:
- Backend yok: Supabase, auth ve gerçek veri eklenmedi; tüm veri mock.
  Sipariş kontrolleri ve `kalan_adet` güncellemesi Supabase'de tek bir RPC
  içinde atomik yapılmalı (bkz. `MockOrderRepository` yorumu). Gerçek
  ödemede akış sunucuya taşınacak (paket ayır → iyzico/PayTR → webhook ile
  kesinleştir); şimdilik istemci "öde → sipariş oluştur → hata olursa iade"
  sırasını izliyor.
- Komisyon oranı mock'ta sabit 0 (ücretsiz dönem); `businesses` tablosu yok.
- Siparişler yalnızca bellekte; uygulama kapanınca silinir. Süresi geçen
  `odendi` siparişler yalnızca listede "geçmiş"e düşer, `gelmedi` yapılmaz.
- Gerçek giriş yok: tek mock kullanıcı. "Çıkış yap" yalnızca SnackBar
  gösterir; hesap silme yalnızca mock kullanıcıyı siler (siparişler,
  favoriler, tercihler bellekte kalır). Supabase'de silme bir Edge Function
  ile kullanıcıyı ve ilişkili verileri silmeli. Profil güncellemesinde
  e-posta/telefon doğrulaması (doğrulama e-postası/SMS) yok.
- Profil bilgileri, bildirim tercihleri ve konum tercihi yalnızca bellekte.
  Bildirim tercihleri push gönderimine bağlı değil (2. aşama).
- "Kart ekle" ve ödeme yöntemi "Değiştir" işlevsiz ("Yakında"). KVKK ve
  kullanım koşulları metni taslak; yayın öncesi hukuki metin gerekli.
- İşletme modu yalnızca "yakında" sayfası.
- Arama istemcide süzülüyor; Supabase'de metin ve mesafe süzmesi RPC'ye
  taşınmalı. Arama/filtre durumu yalnızca bellekte.
- Puan yalnızca bellekte (`Order.rating`); Supabase'de `reviews` tablosuna
  yazılacak. Yazılı yorum 2. aşamada.
- Favoriler ve bildirim tercihleri yalnızca bellekte; uygulama kapanınca
  silinir. "Paket çıkınca bildirim" anahtarı yalnızca tercihi kaydeder; push
  bildirimi 2. aşamada.
- Harita yalnızca Ara sekmesinde; Keşfet'te harita yok. OSM'nin ücretsiz
  karo sunucusu kullanılıyor (kullanım artarsa ücretli sağlayıcıya geçilmeli).
  Semt listesi sabit (5 Kadıköy semti); adres arama/ters geocoding yok
  ("Mevcut konumum" seçiliyken ad olarak "Mevcut konumun" yazar). Sipariş
  onayında mesafe gösterilmiyor (yalnızca "Adres").
- İşlevsiz butonlar: Keşfet'teki bildirim zili, paylaş, ödeme yöntemi
  "Değiştir" ("Yakında"), "Tümünü gör" (şimdilik Ara'ya gider).
- Teslim doğrulama (işletme QR okuma) yok; teslim yalnızca debug uzun
  basışıyla taklit ediliyor.
- Modeller düz sınıf; freezed/json_serializable henüz kullanılmıyor.
- Metinler kod içinde; ARB dosyalarına taşınmadı.
- Nunito çalışma anında indiriliyor; assets'e gömülmedi. `google_fonts` ^8'de
  sabit (9.x mevcut Flutter sürümüyle derlenmiyor).
- Görünüm (Profil dahil), yol tarifi, QR okunabilirliği, konum izni ve
  harita karoları gerçek cihazda doğrulanmadı.

Sıradaki adım: işletme modu (paket ekleme, rezervasyon listesi, QR okuma ile
teslim doğrulama), ardından Supabase + auth.

## Kod tarzı
- `flutter analyze` uyarısız olmalı; `dart format` uygulanmış olmalı.
- Widget'lar küçük ve tek sorumluluklu; iş mantığı provider/repository'de.
- Yeni özellik eklerken ilgili repository için test yaz.
