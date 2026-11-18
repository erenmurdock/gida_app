# Proje: Gıda israfını önleyen pazar yeri uygulaması (Türkiye)

## Ürün özeti
Restoran, fırın, pastane ve marketlerin gün sonunda satamadığı ama tüketilebilir
ürünleri "sürpriz paket" olarak indirimli sattığı mobil uygulama. Kullanıcı
yakındaki işletmeleri görür, paketi rezerve eder/öder, belirlenen saat aralığında
işletmeye gidip teslim kodu veya QR ile teslim alır. Gelir modeli: işletmeden komisyon.

İşletme paneli aynı Flutter uygulaması içinde "işletme modu" olarak çalışır
(bkz. "Hesap modeli").

## Hesap modeli
- Herkes müşteri olarak kayıt olur; kayıtta rol sorulmaz.
- İşletme, Profil'deki "İşletme sahibi misin?" kartından başvuruyla eklenir
  ve admin onayı gerekir (şimdilik mock 1 sn sonra otomatik onaylar).
  Başvuran kişi işletmenin `sahip` üyesi olur.
- Bir kullanıcı birden fazla işletmede `sahip` veya `calisan` olabilir.
  `users` tablosunda tek bir "rol" alanı YOKTUR; üyelik `business_members`
  tablosundadır. Admin yetkisi ayrı bir alandır (`users.is_admin`).
- Onaylı işletmesi olan kullanıcı aynı hesapta müşteri modu ile işletme modu
  arasında geçiş yapar. İşletme modu ayrı bir go_router dalıdır (`/business`);
  müşteri alt barı orada görünmez.
- RLS: işletme verisine (paketler, o işletmenin siparişleri, IBAN/vergi no)
  yalnızca `business_members` üyeleri erişir; müşteriler işletmenin yalnızca
  herkese açık alanlarını (ad, adres, konum, kategori, puan) ve yalnızca
  `durum = onaylandi` olanları görür.

## Teknoloji
- Flutter (iOS + Android), Dart null-safety
- State management: Riverpod
- Navigasyon: go_router
- Backend: Supabase (PostgreSQL + PostGIS, Auth, Storage, Realtime)
- Harita: flutter_map + Stadia Maps karoları (bkz. "Harita (Stadia)") — Google Maps yerine maliyet nedeniyle
- Konum: geolocator
- QR: qr_flutter (üretme), mobile_scanner (okuma); permission_handler yalnızca
  "Ayarları aç" için (kamera iznini mobile_scanner ister)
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
`lib/core/theme/app_theme.dart` (Material 3 `ThemeData`). Font: **Nunito**,
uygulamaya gömülü (`assets/fonts`, pubspec `fonts:`; 400/500/600/700/800;
lisans `assets/fonts/OFL.txt`). `google_fonts` kullanılmaz, font ağdan
indirilmez. Yeni bir ağırlık (ör. 900) kullanılacaksa dosyası da eklenmeli;
yoksa en yakın ağırlık çizilir.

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

## Harita (Stadia)
Kaynak: `lib/core/map/` (`app_tile_layer.dart`: `AppTileLayer`,
`mapTilesEnabledProvider`, `stadiaApiKeyProvider`, `stadiaTileUrl`,
`tileCacheKey`; `map_attribution.dart`: `MapAttribution`),
`lib/core/constants/map_constants.dart` (URL, stil, kimlik, önbellek sınırı:
tek yer). Testler `test/core/map/`.
- **Karolar**: Stadia Maps, stil `alidade_smooth`, Retina (`{r}`), en çok
  zoom 20. OpenStreetMap'in karo sunucusu KULLANILMAZ (ticari kullanımı ve
  `com.example` istemcileri kabul etmiyor).
- **Anahtar**: `STADIA_API_KEY` (`AppConfig.stadiaApiKey`), `SUPABASE_*` gibi
  `--dart-define-from-file=env/dev.json` ile gelir (örnek: `env/dev.example.json`).
  Anahtar boşsa OSM'ye GERİ DÖNÜLMEZ: karo katmanı kurulmaz, harita/iğneler/
  attribution çalışır, debug'da tek uyarı loglanır. Mock modda da aynı.
- **Prod**: dev anahtarıyla paylaşılmaz; prod için Stadia'da AYRI property /
  anahtar açılır (ayrı `env/prod.json`). Ücretsiz plan yalnızca geliştirme ve
  ticari olmayan kullanım içindir; pilotta (gerçek kullanıcı) Starter plana
  geçilmeli. Kredi bitince Stadia 429 döner (karolar boş görünür).
- **Kimlik**: `TileLayer.userAgentPackageName` = `MapConstants.userAgentPackageName`
  (şimdilik `com.example.gida_app`, Android applicationId). Uygulama kimliği
  değişince YALNIZCA bu satır güncellenir (iOS bundle id farklı:
  `com.example.gidaApp`).
- **Kaynak gösterimi**: `MapAttribution` her zaman görünür: "© Stadia Maps ·
  © OpenMapTiles · © OpenStreetMap"; her biri kendi sayfasına gider (44px
  yükseklik). Stadia şartı; kaldırılmaz.
- **Önbellek**: flutter_map yerleşik `BuiltInMapCachingProvider`
  (flutter_map ≥ 8.2, ek paket yok); boyut sınırı 100 MB
  (`MapConstants.tileCacheMaxBytes`, yalnızca provider kurulurken uygulanır,
  yumuşak sınır); tazelik sağlayıcının HTTP başlıklarına göre (`overrideFreshAge`
  yok); anahtar `api_key`'siz URL'den üretilir (anahtar değişince önbellek
  geçersiz olmaz). Toplu/önceden indirme YOK (Stadia şartları yasaklıyor).

## Yayın derlemesi
Kaynak: `lib/core/config/app_config.dart` (`resolveAppConfig`, saf; testler
`test/core/config/`), hata ekranı `config_error_screen.dart`.
- Komut: `flutter build appbundle --release --dart-define-from-file=env/prod.json`
  (örnek: `env/prod.example.json`; gerçek `env/prod.json` git'e girmez).
- Release'de (`kReleaseMode`) veri kaynağı HER ZAMAN `supabase`: `DATA_SOURCE`
  boşsa supabase; `mock` ya da bilinmeyen değer REDDEDİLİR. `SUPABASE_URL`,
  `SUPABASE_PUBLISHABLE_KEY` ve `STADIA_API_KEY` zorunlu. Biri eksik/hatalıysa
  `main` hiçbir servisi başlatmadan Türkçe "Uygulama yapılandırması eksik"
  ekranını açar (yalnızca değişken adları; değerler ekranda/logda yok).
- Debug/profile değişmedi: varsayılan mock, hiçbir değer zorunlu değil
  (Stadia anahtarı yoksa karo yok).
- Prod için AYRI Supabase projesi, ayrı Firebase projesi (`google-services.json`,
  FCM servis hesabı) ve ayrı Stadia property/anahtarı kullanılır; dev
  anahtarlarıyla paylaşılmaz.

## Tasarımlar
- Tasarımlar `design/` klasöründe durur (ör. `design/kesfet.png`). Yeni ekran
  yaparken önce oradaki görsele bak.
- Ekranın her bileşeni ayrı dosyada: `features/<feature>/presentation/widgets/`.
- Fiyat, mesafe ve saat biçimleri için `core/utils/formatters.dart` kullanılır
  ("60 ₺", "0,4 km", "19:00–20:00").

## Veri modeli (özet)
Kaynak: `supabase/migrations/` (ilk şema: `*_init_schema.sql`). Tüm tablolar
`public`, PostGIS `extensions` şemasında. Id'ler uuid; her tabloda
`olusturma_zamani timestamptz default now()`; tüm zamanlar `timestamptz`.

Enum'lar: `isletme_durumu` (beklemede|onaylandi|reddedildi), `uye_rolu`
(sahip|calisan), `isletme_kategorisi` (firin|pastane|restoran|market|kafe —
`BagCategory` adları), `siparis_durumu` (odendi|teslim_edildi|iptal_musteri|
iptal_isletme|gelmedi), `odeme_yontemi` (online|teslimde), `odeme_durumu`
(bekliyor|alindi|iade_edildi).

- users(id → auth.users on delete cascade, ad, telefon, email, is_admin not
  null default false) — rol alanı yok. Satırı `auth.users` insert trigger'ı
  (`handle_new_user`, security definer) oluşturur; e-posta/telefon auth'tan,
  ad `raw_user_meta_data.ad`'dan. Auth'taki sonraki telefon/e-posta
  değişikliği `handle_user_contact_change` trigger'ıyla senkronlanır (8a);
  `ad` senkronlanmaz.
- businesses(id, ad, adres, konum geography(Point,4326) + GIST, kategori not
  null, durum default beklemede, commission_rate numeric(5,4) 0..1 default
  0.15, free_until, onay_zamani) — yalnızca herkese açılabilecek alanlar.
  `onaylandi` ise `onay_zamani` dolu olmalı (CHECK). `free_until` = onay + 1
  ay (onay RPC'si yazacak); `commission_rate` ücretsiz dönemden sonraki oran.
  Puan ve değerlendirme sayısı `reviews`'tan `business_rating` ile
  hesaplanır (bkz. "Okuma RPC'leri ve görünümleri").
- business_private(business_id PK/FK, yetkili_ad, vergi_no 10-11 rakam,
  iban `TR`+24 rakam) — hassas alanlar ayrı tabloda, çünkü RLS sütun
  gizleyemez; yalnızca işletme üyelerine açılacak.
- business_members(user_id, business_id, rol) — PK (user_id, business_id)
- favorites(user_id, business_id, bildirim default true) — favoriler İŞLETME
  bazlıdır; PK (user_id, business_id). `bildirim`: paket çıkınca push
- bags(id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati
  numeric(10,2), adet, kalan_adet, teslim_baslangic, teslim_bitis, tarih date,
  etiketler text[]) — satılan = adet − kalan_adet. CHECK: fiyatlar > 0,
  satis < normal, adet > 0, 0 ≤ kalan_adet ≤ adet, bitis > baslangic.
  `tarih` = teslim_baslangic'ın Europe/Istanbul günü; `set_bag_tarih`
  trigger'ı her yazımda hesaplar (gönderilen değer ezilir).
- orders(id, bag_id (on delete restrict), user_id (müşteri; hesap silinince
  null — hakediş kaydı kalır), durum default odendi, odeme_yontemi default
  online, odeme_durumu not null (varsayılan yok), odeme_id null, tutar
  numeric(10,2), commission_rate, teslim_zamani, adet smallint > 0 default 1)
  — `adet`: bir siparişte 1–2 paket (tek ödeme, tek teslim kodu; istemcide
  `Order.quantity`); `tutar` = satış fiyatı × adet. Üst sınır iş kuralıdır
  (`create_order`), CHECK değil.
  — `tutar` ve `commission_rate`: sipariş anındaki değerlerin kopyası.
  `teslim_zamani`: teslim doğrulandığı an (yalnızca ve her zaman
  `teslim_edildi`'de dolu).
  — `durum = odendi` "aktif rezervasyon" demektir; teslimde ödemeli sipariş
  de `odendi` ile başlar. Para bilgisi `odeme_durumu`'ndadır: online →
  `alindi` ile başlar, iptalde `iade_edildi` olabilir, gelmedi'de `alindi`
  kalır; teslimde → `bekliyor` ile başlar, teslimde (`verify_pickup`)
  `alindi` olur, iptal/gelmedi'de `bekliyor` kalır, iade olmaz. CHECK'ler bu
  kuralları zorlar (teslim_edildi ⇒ alindi; teslimde: alindi ⇔
  teslim_edildi; online ≠ bekliyor; iade_edildi ⇒ iptal).
- order_pickup_codes(order_id PK/FK, teslim_kodu tam 6 rakam) — kod ayrı
  tabloda: işletme üyeleri siparişi görür ama kodu ASLA okuyamaz; yalnızca
  sipariş sahibi ve `verify_pickup` erişir.
- reviews(id, order_id unique, puan smallint 1..5, yorum null) — yorum 2. aşamada

Silme: users/businesses silinince üyelik, favori, business_private, paket
cascade; siparişi olan paket silinemez (restrict); sipariş silinince kod ve
puan cascade. RLS her tabloda açık; politikalar ve yetkiler
`*_rls_policies.sql`'de (bkz. "Yetki özeti").

### Yetki özeti
Kaynak: `supabase/migrations/*_rls_policies.sql`; kontrol betiği
`supabase/tests/rls_check.sql` (SQL Editor'de tek seferde çalışır, rollback ile
biter, her kontrol için GEÇTİ/KALDI). O: okuma, Y: yazma, —: yok. "kendi" =
`auth.uid()`'e ait satır; "işletme" = üyesi olduğu işletme.

| Tablo | anon | Müşteri | Çalışan | Sahip |
|---|---|---|---|---|
| users | — | O/Y: kendi satırı, yalnızca `ad` | müşteri gibi | müşteri gibi |
| businesses | O: onaylı (açık sütunlar) | O: onaylı | O: + kendi işletmesi (her durumda) | çalışan gibi; Y: ad, adres, konum, kategori |
| business_private | — | — | — | O/Y: yetkili_ad, vergi_no, iban |
| business_members | — | O: kendi üyelikleri | O: kendi üyeliği | O: işletmenin tüm üyeleri |
| favorites | — | O/ekle/sil: kendi; Y: `bildirim`; yalnızca onaylı işletme | müşteri gibi | müşteri gibi |
| bags | O: onaylı işletmelerin | O: onaylı işletmelerin | O: + işletmenin; ekle/Y/sil: işletmenin (ekleme yalnızca onaylıysa) | çalışan gibi |
| orders | — | O: kendi | O: işletmenin paketlerinin | çalışan gibi |
| order_pickup_codes | — | O: kendi siparişinin | — (ASLA) | — (ASLA) |
| reviews | — | O: kendi; ekle: kendi `teslim_edildi` siparişine (order_id, puan) | O: işletmenin | çalışan gibi |
| device_tokens | — | — (yalnızca `register/unregister_device_token`) | müşteri gibi | müşteri gibi |
| notification_settings | — | O/ekle: kendi; Y: `paket_cikti`, `teslim_hatirlatma` | müşteri gibi | müşteri gibi |
| notification_outbox | — | — (ASLA; postacı service_role RPC'leriyle) | — | — |

- Tabloda yazmayan her şey (orders/kod/üyelik/işletme yazma, işletme
  başvurusu) RPC ile olacak. Müşteri satırının (adının) işletmeye
  gösterilmesi politikayla AÇILMAZ; en az veri döndüren RPC ile çözülecek.
- Gizli sütunlar (hiçbir istemci rolü SELECT edemez): `businesses.commission_rate,
  free_until, onay_zamani`, `orders.commission_rate, odeme_id`. Bu iki tabloda
  istemci `select *` kullanamaz (permission denied); sütunlar açıkça yazılır.
  İşletme paneli bunları RPC ile alacak.
- Yazılamaz alanlar GRANT'le korunur (politikayla değil): `users.is_admin/
  email/telefon`, işletmenin `durum`/komisyon alanları, `bags.kalan_adet/
  business_id/tarih`, `reviews.yorum` (2. aşamada açılacak).
- `bags.kalan_adet`: `set_bag_kalan_adet` trigger'ı insert'te `adet`e eşitler;
  `adet` değişince satılanı korur, satılanın altına inmeye izin vermez.
- Yardımcılar `private.is_business_member/_owner` (security definer; `private`
  şeması API'de yayınlanmaz). Bunları kullanan her politika `to authenticated`;
  anon'un değerlendirdiği politikalar private'a dokunmaz.
- Yeni tablo ekleyen her migration: `revoke all ... from anon, authenticated`,
  sonra yalnızca gereken (gerekirse sütun bazlı) GRANT'ler ve politikalar;
  `rls_check.sql`'e kontrol eklenir.

### Okuma RPC'leri ve görünümleri
Kaynak: `supabase/migrations/*_read_rpcs.sql`; kontrol betiği
`supabase/tests/read_rpcs_check.sql` (`rls_check.sql` ile aynı düzen).
Hepsini anon ve authenticated çağırır/okur (giriş öncesi göz atma); EXECUTE
PUBLIC'ten alınmış, yalnızca bu iki role verilmiş. Yalnızca
`durum = onaylandi` işletmeler (açık süzgeç: üye politikası sahibine
beklemedeki işletmesini de gösterir); gizli sütunlar hiçbir çıktıda yok.

| Ad | Tür | Parametreler | Dönüş | Kullanan |
|---|---|---|---|---|
| `nearby_bags` | RPC (invoker) | `p_lat, p_lng` (float8), `p_yaricap_m` (varsayılan 10000, en fazla 50000) | `setof bag_listing`, mesafeye göre | Keşfet (yakındaki, "Az önce eklendi": `olusturma_zamani` ile istemcide) |
| `search_bags` | RPC (invoker) | `nearby_bags`'inkiler + `p_metin`, `p_kategoriler isletme_kategorisi[]`, `p_max_fiyat`, `p_simdi_alinabilir`, `p_etiketler text[]`, `p_siralama` (`mesafe`\|`fiyat`\|`teslim_saati`) | `setof bag_listing` | Ara (`SearchFilters`; `maxDistanceKm` → `p_yaricap_m`, "sınırsız" = 10000) |
| `bag_listings` | görünüm (`security_invoker`) | PostgREST süzgeci: `id = …` ya da `business_id in (…) and bugun` | paket + işletmenin açık alanları, `lat/lng`, puan, `bugun`, `konum` | Paket detayı, Favoriler'in bugünkü paketleri (yarıçaptan bağımsız) |
| `business_listings` | görünüm (`security_invoker`) | `id = …` / `id in (…)` | `id, ad, adres, kategori, konum, lat, lng, puan, degerlendirme_sayisi, olusturma_zamani` | `getBusinessById`, Favoriler kartı |
| `business_rating` | fonksiyon (security definer) | `p_business_id` | tek satır `(puan numeric(3,2), degerlendirme_sayisi)`; onaysız/yok → (0, 0) | görünümler (doğrudan /rpc ile de çağrılabilir) |

- `bag_listing` (tip): `id, business_id, baslik, aciklama, normal_fiyat,
  satis_fiyati, adet, kalan_adet, teslim_baslangic, teslim_bitis, tarih,
  etiketler, olusturma_zamani, isletme_ad, isletme_adres, kategori, lat, lng,
  puan, degerlendirme_sayisi, mesafe_m`. Puan yoksa 0.
- `nearby_bags`: bugünün (`bags.tarih` = bugünün Europe/Istanbul günü)
  paketleri; tükenen ve rezervasyonu kapanan DAHİL (kart durumu istemcide).
  Geçersiz konum/yarıçap → 22023.
- `search_bags`: `nearby_bags` üzerine kurulu; yalnızca rezerve edilebilenler
  (`kalan_adet > 0`, şimdi < bitiş − 30 dk). Metin: HER kelime işletme adı,
  açıklama veya kategori adında (Türkçe katlama I→ı, İ→i; joker yok).
  Etiketler: hepsi. Eşitlikte mesafe. Bilinmeyen sıralama → 22023.
- `business_rating` tek security definer parça: anon `reviews`'ı okuyamaz;
  yalnızca toplu sonuç döner. Ortak temel görünümdür, fonksiyon değil:
  `set search_path = ''` olan fonksiyonlar planlayıcıda açılmaz.
- Performans notu: businesses'ta RLS olduğu için sızdırmaz olmayan PostGIS
  operatörleri GIST indeks koşulu olamayabilir; plan bags(tarih)
  indeksinden başlar. Veri büyüyünce EXPLAIN ile bakılmalı.

### Sipariş RPC'leri (müşteri tarafı)
Kaynak: `supabase/migrations/*_order_rpcs.sql`; kontrol betiği
`supabase/tests/order_rpcs_check.sql` (aynı düzen; çok adımlı kontroller
`expect_seq_*`). Üçü de security definer, `search_path = ''`; EXECUTE
yalnızca authenticated (anon/PUBLIC'ten alınmış). `verify_pickup` ve işletme
tarafı Aşama 7'de.

| Ad | Parametreler | Dönüş | Ne yapar |
|---|---|---|---|
| `create_order` | `p_bag_id`, `p_adet` (1..2, varsayılan 1), `p_odeme_yontemi` (varsayılan online), `p_odeme_id` (online'da zorunlu, teslimde null) | sipariş uuid'i | Sıra: oturum → parametreler → paket → işletme onaylı → bugünün paketi ve şimdi < bitiş − 30 dk → kullanıcı+işletme+gün advisory xact kilidi altında iptal edilmemiş adet toplamı + p_adet ≤ 2 → atomik stok (`kalan_adet >= p_adet`) → sipariş (komisyon: şimdi < free_until ise 0, değilse işletme oranı; online → alindi, teslimde → bekliyor) → pgcrypto ile 6 haneli kod (ret örneklemesi; işletmenin o günkü aktif siparişlerinde benzersiz) |
| `cancel_order` | `p_order_id` | void | Yalnızca sahibi; satır FOR UPDATE; aktif (odendi ve bitiş geçmemiş); şimdi ≤ başlangıç − 2 saat; `iptal_musteri`, `kalan_adet += adet`. `odeme_durumu` değişmez (online iade onaylanana kadar alindi, teslimde bekliyor) |
| `my_orders` | `p_order_id` (null = hepsi), `p_aktif` (true = aktif, false = geçmiş, null = hepsi) | `setof order_listing` | Müşterinin TEK okuma yolu (Siparişlerim, onay ekranı, puan). Aktifler teslim başlangıcına göre, sonra geçmiş yeniden eskiye |

- `order_listing`: `id, bag_id, business_id, baslik, isletme_ad, isletme_adres,
  kategori, lat, lng, teslim_baslangic, teslim_bitis, tarih, adet, tutar,
  birim_fiyat (tutar/adet), normal_tutar (paketin GÜNCEL normal_fiyat × adet),
  durum, gorunen_durum, odeme_yontemi, odeme_durumu, teslim_kodu, puan,
  olusturma_zamani, teslim_zamani`. Gizli sütun yok (commission_rate,
  odeme_id, user_id, free_until ...).
- `my_orders` definer'dır çünkü işletme onaydan çıkınca businesses/bags
  RLS'i satırı gizler; müşteri yine de KENDİ geçmişini görür. Süzgeç
  `o.user_id = auth.uid()`; işletme üyesi müşterinin kodunu buradan da göremez.
- `gorunen_durum`: `durum = odendi` ve şimdi ≥ teslim_bitis → `gelmedi`
  (okuma tabloyu güncellemez; `gelmedi-isaretle` işi 15 dk'da bir aynı
  koşulla yazar, bkz. "Hesap ve zamanlanmış işler"). İstemci bunu kullanır.
  `cancel_order` da böyle siparişi aktif saymaz.
- Puan verme RPC'siz: `reviews` insert (RLS: kendi `teslim_edildi`
  siparişi). 23505 → `AlreadyRatedException`, 42501 →
  `OrderNotRateableException`, 23514 → puan aralık dışı.
- Hata kodları (SQLSTATE, sınıf `GA`; PostgREST `code`, HTTP 400; `detail` JSON):

| Kod | Anlam | İstemci karşılığı |
|---|---|---|
| GA001 | oturum yok | (giriş / genel hata) |
| GA002 | paket yok | `BagNotFoundException` |
| GA003 | işletme onaylı değil | `BagNotFoundException` |
| GA004 | rezervasyon kapalı (bugünün paketi değil ya da bitiş − 30 dk geçti) | `ReservationClosedException` |
| GA005 | tükendi, `{"kalan_adet": n}` | `SoldOutException(remaining: n)` |
| GA006 | günlük sınır, `{"onceki_adet": n}` | `LimitExceededException(alreadyOrdered: n)` |
| GA007 | ödeme bilgisi eksik/geçersiz | (programlama hatası) |
| GA008 | sipariş yok ya da başkasının | `OrderNotFoundException` |
| GA009 | sipariş aktif değil | `OrderNotActiveException` |
| GA010 | ücretsiz iptal süresi doldu | `CancellationClosedException` |
| 22023 | adet 1..2 dışı | (programlama hatası) |
| 42501 | anon çağırdı | (giriş) |

- GÜVENLİK AÇIĞI (bilinçli, mock ödeme dönemi): `create_order` online
  ödemede `p_odeme_id`'ye güvenir; istemci ödemeden "ödenmiş" sipariş
  açabilir. Gerçek ödemede (2. aşama) ödeme sunucuda doğrulanmalı ve
  `create_order`'ın EXECUTE'u authenticated'dan alınıp Edge Function /
  webhook'a bırakılmalı.

### İşletme RPC'leri ve paket kuralları (Aşama 7a)
Kaynak: `supabase/migrations/*_business_rpcs.sql`; kontrol betiği
`supabase/tests/business_rpcs_check.sql` (aynı düzen). Hepsi security
definer, `search_path = ''`; EXECUTE yalnızca authenticated. Dart tarafı
bağlı (panel 7b-1, `apply`/`verify_pickup` 7b-2). Üyelik kontrolü `private.require_member`.

| Ad | Parametreler | Dönüş | Kim | Ne yapar |
|---|---|---|---|---|
| `apply_business` | `p_ad, p_kategori, p_adres, p_lat, p_lng, p_yetkili_ad, p_vergi_no, p_iban` | işletme uuid'i | oturumlu herkes | `businesses` (beklemede) + `business_private` + `business_members` (sahip), tek transaction. Sunucuda doğrular (IBAN normalize + mod-97, vergi no 10-11 rakam, konum). Aynı anda en fazla 1 bekleyen başvuru; 24 saatte 3 başvuru |
| `approve_business` | `p_business_id`, `p_commission_rate` (isteğe bağlı, 0..1) | void | `users.is_admin` | beklemede\|reddedildi → onaylandi; `onay_zamani = now()`, `free_until = onay + 1 ay` (İstanbul takvimi); oran verilmezse şemadaki kalır. Zaten onaylıysa GB007 |
| `reject_business` | `p_business_id` | void | `users.is_admin` | yalnızca beklemede → reddedildi. Gerekçe saklanmaz |
| `my_businesses` | `p_business_id` (null = hepsi) | `setof my_business_listing` | üye | Üyelikler + işletme (her durumda) + `rol` + puan. `commission_rate, free_until, onay_zamani, yetkili_ad, vergi_no, iban` YALNIZCA sahibe (çalışanda null). Üye olunmayan id → boş |
| `business_orders` | `p_business_id, p_baslangic, p_bitis` (teslim başlangıcı `[bas, bit)`, en çok 92 gün) | `setof business_order_listing` | sahip + çalışan | `id, bag_id, baslik, musteri_ad, adet, tutar, birim_fiyat, teslim_baslangic, teslim_bitis, tarih, durum, gorunen_durum, odeme_yontemi, odeme_durumu, olusturma_zamani, teslim_zamani`. `musteri_ad` kısa ("Deniz K."; ad yok/hesap silinmiş → null). Kod, user_id, telefon, komisyon YOK |
| `business_earnings` | `p_business_id`, `p_ay date` (null = bu ay) | tek satır `business_earnings_summary` | YALNIZCA sahip | Aylık kazanç (aşağıya bak) |
| `business_follower_count` | `p_business_id` | integer | sahip + çalışan | `favorites.bildirim = true` sayısı |
| `add_bag_quantity` | `p_bag_id, p_adet` (1..1000) | yeni `kalan_adet` | sahip + çalışan | Atomik `adet += n` (istemci toplamı hesaplamaz) |
| `verify_pickup` | `p_business_id, p_kod`, `p_order_id` (null = elle kod), `p_erken_izin` (varsayılan false) | tek satır `pickup_result` | sahip + çalışan | Teslim doğrulama (aşağıya bak) |

- **Kazanç kuralı** (`business_earnings`): yalnızca `odeme_durumu = alindi`.
  *teslim*: `durum = teslim_edildi`. *gelmedi*: online ödenmiş ve gelinmemiş
  (`durum = gelmedi` YA DA türetilmiş: `odendi` + `teslim_bitis` geçmiş);
  teslimde ödemeli gelmedi sayılmaz. İptaller (iade edilmiş ya da iadesi
  bekleyen) sayılmaz. Ay = `bags.tarih`'in ayı. net = Σ tutar × (1 −
  siparişteki `commission_rate`). Sütunlar: `ay, teslim_siparis_sayisi,
  teslim_paket_adedi, teslim_brut, teslim_net, gelmedi_siparis_sayisi,
  gelmedi_paket_adedi, gelmedi_brut, gelmedi_net, brut_tutar,
  komisyon_tutar, net_kazanc`.
- **`verify_pickup` sonuçları HATA DEĞİL**, dönüş satırının `sonuc`
  alanıdır (raise yanlış deneme kaydını da geri alırdı). Yalnızca
  oturum/üyelik raise edilir (GB001/GB002). `pickup_result`: `sonuc,
  kalan_deneme, kilit_bitis, order_id, bag_id, baslik, musteri_ad, adet,
  tutar, teslim_baslangic, teslim_bitis, durum, odeme_yontemi, odeme_durumu,
  teslim_zamani` (sipariş alanları yalnızca kod doğru ve sipariş bu
  işletmeninse dolu; kod asla dönmez).

  | `sonuc` | İstemci karşılığı (7b) |
  |---|---|
  | `teslim_edildi` | başarı |
  | `kod_bulunamadi` | `PickupCodeNotFoundException` |
  | `baska_isletme` | `PickupWrongBusinessException` |
  | `bugun_degil` | `PickupNotTodayException` |
  | `iptal` | `PickupCancelledException` |
  | `zaten_teslim` | `AlreadyPickedUpException(teslim_zamani)` |
  | `suresi_gecti` | `PickupExpiredException(teslim_bitis)` |
  | `erken` | `PickupTooEarlyException` (sonra `p_erken_izin: true`) |
  | `kilitli` | `PickupLockedException(until: kilit_bitis)` |

  Sıra mock ile aynı: kod biçimi → sipariş → işletme → bugün mü → iptal /
  zaten teslim / süresi geçti → erken → koşullu UPDATE (`teslim_edildi`,
  `teslim_zamani = now()`, `odeme_durumu = alindi`).
- **Kaba kuvvet**: denemeler `pickup_attempts`'e yazılır (istemciye yetki
  yok; denenen kod saklanmaz). Sipariş başına 15 dk'da 5 yanlış kod →
  sipariş 15 dk `kilitli` (doğru kod da reddedilir; kilitliyken deneme
  sayılmaz). Siparişe bağlanamayan yanlışlar (elle kod, bulunamayan ya da
  başka işletmeye ait id) işletme başına 15 dk'da 10 → elle kod 15 dk
  kilitli (QR ile kendi siparişi etkilenmez). `baska_isletme` yalnızca id +
  DOĞRU kodla döner; elle kodla başka işletmenin siparişi aranmaz. Biçimi
  bozuk kod tahmin sayılmaz.
- **Paket kuralları** (`bags_business_rules` trigger'ı; doğrudan yazma RLS
  ile açık kalır). Yalnızca `current_user = authenticated` yazımlarına
  uygulanır; postgres (seed, kontrol betikleri, definer RPC'ler) muaf.
  INSERT: teslim günü bugün (GB009), `teslim_bitis > now()` (GB010);
  onaysız/üye değilse RLS 42501. UPDATE: işletme onaylı (GB008), gün
  değişemez (GB009), `teslim_bitis > now()` — biten paket düzenlenemez
  (GB010), satılan > 0 ise `normal_fiyat, satis_fiyati, teslim_baslangic,
  teslim_bitis` değişemez (GB011). "Günde 1 paket" sunucuda ZORLANMAZ
  (panel sınırı).
- **Admin akışı**: çekirdek `private.approve_business_core /
  reject_business_core` yetki kontrolü yapmaz, istemci rollerinde EXECUTE'u
  yoktur. Admin şimdilik Supabase SQL Editor'den
  `supabase/admin/isletme_onay.sql` ile çalışır (bekleyenleri listeler,
  çekirdeği çağırır; SQL Editor'de `auth.uid()` boş olduğundan public
  sarmalayıcılar orada GB001 verir). Tablo elle güncellenmez. Uygulamadan
  onay için `users.is_admin = true` gerekir (admin paneli yok).
- Hata kodları (sınıf `GB`):

| Kod | Anlam |
|---|---|
| GB001 | oturum yok |
| GB002 | işletme yok ya da üyesi değilsin (tek kod; varlık sızmaz) |
| GB003 | yalnızca sahip (`business_earnings`) |
| GB004 | yalnızca admin |
| GB005 | başvuru verisi geçersiz, `{"alan": "ad\|kategori\|adres\|konum\|yetkili_ad\|vergi_no\|iban"}` |
| GB006 | başvuru sınırı, `{"neden": "bekleyen"\|"sinir"}` |
| GB007 | işletme bu geçişe uygun durumda değil |
| GB008 | paket: işletme onaylı değil |
| GB009 | paket: teslim günü bugün değil / gün değiştirilemez |
| GB010 | paket: teslim bitişi şimdiden sonra olmalı |
| GB011 | paket: satış başladı, fiyat/saat değişemez |
| GB012 | paket yok (`add_bag_quantity`) |
| 22023 | geçersiz parametre (oran, aralık, adet) |

### Hesap ve zamanlanmış işler (Aşama 8a)
Kaynak: `supabase/migrations/*_account_and_jobs.sql`, Edge Function
`supabase/functions/delete-account/index.ts`; kontrol betiği
`supabase/tests/account_jobs_check.sql` (aynı düzen). Tüm fonksiyonlar
security definer, `search_path = ''`; hiçbirinin EXECUTE'u anon/
authenticated'da yok. Dart tarafı 8b'de bağlandı (bkz. "Aşama 8b").

- **Zamanlanmış işler** (pg_cron, `pg_catalog`'a kurulu; işler adla kurulur,
  aynı adla `cron.schedule` günceller; zamanlar UTC; işi postgres çalıştırır):

  | İş | Takvim | Fonksiyon | Ne yapar |
  |---|---|---|---|
  | `gelmedi-isaretle` | `*/15 * * * *` | `private.mark_no_shows()` → güncellenen sayı | `durum = odendi` ve `now() >= teslim_bitis` → `gelmedi`. `odeme_durumu` DEĞİŞMEZ (online `alindi`, teslimde `bekliyor`); stok geri verilmez. İdempotent |
  | `gunluk-temizlik` | `30 0 * * *` (03:30 TR) | `private.purge_old_records()` | `pickup_attempts` ve `notification_outbox` 30 günden eski; `device_tokens` `son_gorulme` 90 günden eski (B2a); `cron.job_run_details` 7 günden eski |
  | `teslim-hatirlatma` | `*/5 * * * *` | `private.enqueue_pickup_reminders()` → üretilen sayı | "Teslime 30 dk kaldı" kuyruğa (B2a, bkz. "Bildirimler (B2a)") |

  İşin koşulu `gorunen_durum` türetmesiyle birebir aynıdır: `my_orders`,
  `business_orders`, `business_earnings`, `verify_pickup` (`suresi_gecti`),
  `cancel_order` (GA009) işten önce ve sonra aynı sonucu verir. Türetme
  kaldırılmaz (iş 15 dk gecikebilir). İşleri görmek: `select * from cron.job;`,
  geçmiş: `cron.job_run_details`.
- **auth → users senkronu**: `public.handle_user_contact_change`
  (`on_auth_user_contact_changed`, `after update of email, phone on
  auth.users`) `public.users.email/telefon`'u günceller. Auth bu sütunları
  yalnızca doğrulama sonrası yazar. İstemci bu alanları yazamaz (GRANT yok).
- **Hesap silme**: istemci Edge Function'ı çağırır
  (`POST /functions/v1/delete-account`, `Authorization: Bearer <access
  token>`, gövde yok). Fonksiyon token'ı `auth.getUser` ile doğrular (kapıdaki
  kontrol kapalı: `config.toml` `[functions.delete-account] verify_jwt =
  false`), `account_deletion_check(p_user_id)` RPC'sini (EXECUTE yalnızca
  `service_role`) çağırır, sonra `auth.admin.deleteUser` ile YALNIZCA o
  kullanıcıyı siler. Gizli anahtar fonksiyon ortamında hazırdır
  (`SUPABASE_SECRET_KEYS` JSON sözlüğünün `default`'u; yoksa eski
  `SUPABASE_SERVICE_ROLE_KEY`); `secrets set` gerekmez, istemciye asla verilmez.
  - Kurallar tek yerde: `private.account_deletion_blocker`. Aynı kontrol
    `public.users` BEFORE DELETE trigger'ında (`users_before_delete` →
    `private.before_user_delete`) silmeyle aynı transaction'da yeniden
    çalışır: Dashboard/SQL ile silme de engellenir. Trigger ayrıca
    kullanıcının tek sahibi olduğu ONAYLANMAMIŞ ve siparişsiz işletmeleri
    siler (business_private dahil).
  - Yanıtlar (JSON `{code, message, detail}`):

    | HTTP | `code` | Anlam |
    |---|---|---|
    | 200 | — (`{"ok": true}`) | silindi |
    | 401 | `GC001` | oturum yok / token geçersiz (yalnızca fonksiyon üretir) |
    | 409 | `GC002` | aktif sipariş var (`odendi` ve bitiş geçmemiş), `{"aktif_siparis": n}` |
    | 409 | `GC003` | tek sahibi olduğun işletme var (onaylı ya da siparişli), `{"isletme_sayisi": n}` |
    | 500 | `silme_basarisiz` / `yapilandirma` | beklenmeyen hata |

    GC002/GC003 aynı zamanda SQLSTATE'tir (sınıf `GC`; GA/GB ile çakışmaz).
  - Silinince (FK'ler; KVKK):

    | Veri | Sonuç |
    |---|---|
    | `auth.users` (kimlik, oturum, token) | silinir |
    | `public.users` (ad, telefon, e-posta) | cascade, silinir |
    | `favorites`, `business_members` | cascade, silinir |
    | `orders` | kalır, `user_id` null (işletmenin hakedişi); `business_orders.musteri_ad` null |
    | `order_pickup_codes`, `reviews` | kalır (kişiyle bağ yok; puan anonim) |
    | `pickup_attempts` | kalır, `user_id` null (30 gün sonra silinir) |
    | `device_tokens`, `notification_settings`, `notification_outbox` (B2a) | cascade, silinir |
    | onaylanmamış, siparişsiz tek-sahip işletme + `business_private` | silinir |

    Kalanlar: `orders.odeme_id` (ödeme sağlayıcı referansı; bizde kişiyle
    bağı yok), Supabase'in kendi auth günlükleri (`auth.audit_log_entries`,
    platform tarafı), 2. aşamada `reviews.yorum` serbest metni (o zaman
    silmede temizlenmeli).
- **Deploy** (yerel Docker yok; kullanıcı çalıştırır, CLI 3.1.0):
  1. `npx supabase db push`
  2. SQL Editor'de `supabase/tests/account_jobs_check.sql` (ÖZET: 0 kaldı)
  3. `npx supabase functions deploy delete-account --use-api` (`--use-api`
     sunucuda paketler, Docker istemez; `verify_jwt` `config.toml`'dan okunur)
  4. Gizli anahtar için adım yok (varsayılan ortam değişkeni).

### Bildirimler (B2a: veritabanı)
Kaynak: `supabase/migrations/*_bildirimler.sql`; kontrol betiği
`supabase/tests/notifications_check.sql` (aynı düzen; `servis:` adımı
service_role olarak çalışır). Postacı B2b'de yazıldı (bkz. "Bildirimler
(B2b: postacı)"); B3 (Dart: token kaydı, ayarlar, bildirime dokununca
rota) henüz YOK.

- Enum'lar: `cihaz_platformu` (android|ios), `bildirim_turu`
  (paket_cikti|teslim_hatirlatma), `bildirim_durumu` (bekliyor|gonderiliyor|
  gonderildi|hata|suresi_doldu|cihaz_yok).
- **device_tokens**(id, user_id → users cascade, token UNIQUE 1..4096,
  platform, son_gorulme, olusturma_zamani): istemcinin tabloya hiçbir yetkisi
  yok; RPC'lerle yazılır (RLS ile başkasına ait token satırı devralınamazdı).
  `son_gorulme` 90 günden eskiyse `purge_old_records` siler: **uygulama her
  açılışta `register_device_token` çağırmalı** (son_gorulme tazelenir; B3).
- **notification_settings**(user_id PK → users cascade, paket_cikti,
  teslim_hatirlatma; ikisi default true): satır yoksa ikisi de AÇIK sayılır.
  İstemci yalnızca kendi satırını okur/ekler/günceller (iki sütun). İşletme
  bazlı `favorites.bildirim` ayrıca geçerli.
- **notification_outbox** (kuyruk): user_id (cascade), tur, baslik, govde,
  veri jsonb (en az `tur` ve `rota`: `/bag/<id>` ya da `/order/<id>`; ayrıca
  `bag_id`/`business_id` ya da `order_id`), tekil_anahtar UNIQUE (`on
  conflict do nothing` ile tekrar önleme), durum, deneme_sayisi,
  sonraki_deneme (null = artık denenmez), kilit_bitis + kilit_id (iş alma
  kilidi), son_hata, gecerlilik_sonu (sonrası gönderilmez → suresi_doldu),
  gonderim_zamani. Hiçbir istemci rolünün yetkisi yok. 30 günden eski satırlar
  `purge_old_records` ile silinir.
- Token'ı olmayan kullanıcı için kuyruğa satır ÜRETİLMEZ (her iki türde de).
- **"Paket çıktı"**: `bags_paket_cikti` AFTER INSERT trigger'ı, `when
  (current_user = 'authenticated')` (yalnızca istemci insert'i; postgres/seed/
  kontrol betikleri/definer RPC'ler üretmez). WHEN sayesinde fonksiyon
  (`private.enqueue_bag_published`) security definer olabilir. Koşul:
  işletme onaylı, `kalan_adet > 0`, `now() < teslim_bitis − 30 dk`. Alıcı:
  `favorites.bildirim = true`, `paket_cikti` açık, işletmenin üyesi DEĞİL,
  token'ı var. `tekil_anahtar = paket_cikti:<user>:<işletme>:<tarih>` → aynı
  gün ikinci paket, düzenleme, adet ekleme yeni bildirim üretmez.
  `gecerlilik_sonu = teslim_bitis − 30 dk`. Başlık işletme adı; gövde
  "Sürpriz paket açtı · 59,50 ₺ · 19:00–20:00" (`private.format_price`,
  `private.format_time_range`: `formatters.dart` ile aynı biçim, İstanbul
  saati, en dash; Türkçe ek üretilmez). **Fonksiyonun gövdesi `exception when
  others then raise warning` bloğundadır: bildirim üretimi hata verirse
  paket insert'i ASLA başarısız olmaz** (uyarı Postgres günlüğünde görünür).
- **"Teslime 30 dk kaldı"**: `private.enqueue_pickup_reminders()`, cron
  `teslim-hatirlatma` `*/5 * * * *` → başlangıçtan 30–25 dk önce. Koşul:
  `durum = odendi`, `user_id` dolu, `now() ∈ [başlangıç − 30 dk, başlangıç)`,
  sipariş başlangıç − 30 dk'dan ÖNCE verilmiş (geç sipariş hatırlatılmaz),
  `teslim_hatirlatma` açık, token var. `tekil_anahtar =
  teslim_hatirlatma:<order_id>`, `gecerlilik_sonu` = başlangıç. Başlık
  "Teslime 30 dk kaldı", gövde "<işletme> · Paketin 19:00–20:00 arasında
  hazır. Kodun uygulamada.", rota `/order/<id>`. İndeks
  `bags(teslim_baslangic)`.

| Ad | Parametreler | Dönüş | Kim | Ne yapar |
|---|---|---|---|---|
| `register_device_token` | `p_token, p_platform` | void | authenticated | upsert; token başka kullanıcıdaysa bu kullanıcıya taşınır; `son_gorulme = now()` |
| `unregister_device_token` | `p_token` | void | authenticated | yalnızca kendi token'ını siler; başkasınınki/yoksa sessizce hiçbir şey |
| `claim_notifications` | `p_limit` (1..1000, varsayılan 100), `p_kilit_suresi` (0..1 saat, varsayılan 2 dk) | `setof notification_job` (`id, kilit_id, user_id, tur, baslik, govde, veri, deneme_sayisi, gecerlilik_sonu, tokenlar` jsonb `[{token, platform}]`) | YALNIZCA service_role | 1) süresi dolanları `suresi_doldu` yapar; 2) alınabilirleri (`bekliyor`/`hata` ve `sonraki_deneme ≤ now`, ya da kilidi düşmüş `gonderiliyor`) `FOR UPDATE SKIP LOCKED` ile alır → `gonderiliyor`, `kilit_bitis = now + süre`, yeni `kilit_id`; 3) token'ı kalmamışları `cihaz_yok` yapar (döndürmez) |
| `complete_notification` | `p_id, p_kilit_id, p_sonuc` (gonderildi\|hata\|cihaz_yok\|suresi_doldu), `p_hata`, `p_gecersiz_tokenlar text[]` | boolean | YALNIZCA service_role | `kilit_id` eşleşmez / satır artık `gonderiliyor` değilse false (hiçbir şey yazılmaz). hata: `deneme_sayisi + 1`, 5'ten az ise `sonraki_deneme = now + 2^(n−1) dk` (1, 2, 4, 8), 5. hatada null (kalıcı). Geçersiz token'lar o kullanıcıdan silinir |

- Hata kodları (sınıf `GD`): GD001 oturum yok (token RPC'leri); 22023
  geçersiz parametre (boş/uzun token, boş platform, limit, kilit süresi,
  sonuç). Postacı RPC'leri hata yerine dönüş değeri kullanır.
- Kontrol betiği günün her saatinde çalışır (istemci paketi `now()`'da
  başlar, hatırlatma verisi tarihe bağlı değil); sınır saati yok. SKIP
  LOCKED'ın iki bağlantı arasındaki davranışı betikte sınanamaz.
- **Deploy** (kullanıcı çalıştırır):
  1. `npx supabase db push`
  2. SQL Editor'de `supabase/tests/notifications_check.sql` (ÖZET: 0 kaldı);
     `purge_old_records` değiştiği ve `bags`'e trigger eklendiği için
     `account_jobs_check.sql` ve `business_rpcs_check.sql` de yeniden
     çalıştırılmalı.
  3. `select jobname, schedule, active from cron.job;` → `teslim-hatirlatma`
     görünmeli.

### Bildirimler (B2b: postacı)
Kaynak: Edge Function `supabase/functions/send-notifications/` (`index.ts`
akış, `fcm.ts` saf parçalar, `google_auth.ts` OAuth, `fcm_test.ts`),
`supabase/migrations/*_bildirim_postaci.sql`; kontrol betiği
`supabase/tests/postaci_check.sql` (aynı düzen). Push/deploy EDİLDİ
(migration `20261113232135_bildirim_postaci`, `send-notifications` deploy,
Vault ve Edge Function sırları tanımlı, `bildirim-gonder` cron işi aktif,
`postaci_check.sql` 0 KALDI, yanlış sırla 401 testi geçti). B3a (Dart, Android) yazıldı ve emülatörde denendi, bkz. "Bildirimler (B3a: uygulama)" ve "Bildirimler (B4)".

- **Akış**: pg_cron `bildirim-gonder` (`* * * * *`) →
  `private.trigger_notification_sender()` (Vault'tan okur; biri yok/boşsa
  sessizce döner) → `private.request_notification_sender(p_url, p_secret)`
  (kuyrukta alınabilir iş yoksa döner: boş dakikada Edge Function
  çağrılmaz; koşul `claim_notifications`'ınkiyle aynı) → pg_net
  `net.http_post` (timeout 120 sn, başlık `x-bildirim-secret`) → Edge
  Function → `claim_notifications` → FCM HTTP v1 → `complete_notification`.
  İki fonksiyon da security definer, `search_path = ''`, EXECUTE kimseye
  (service_role dahil) açık değil. İç fonksiyon ayrı, çünkü kontrol betiği
  gerçek Vault sırlarına dokunmadan sahte değerlerle sınar.
- **Secret'lar** (migration'da adres/sır YOK):

  | Ad | Yer | Değer |
  |---|---|---|
  | `BILDIRIM_CRON_SECRET` | Edge Function secrets | rastgele sır |
  | `FIREBASE_SERVICE_ACCOUNT` | Edge Function secrets | servis hesabı JSON'u, ham ya da base64(JSON) (`{` ile başlamıyorsa base64 çözülür) |
  | `bildirim_cron_secret` | Vault | `BILDIRIM_CRON_SECRET` ile AYNI değer |
  | `bildirim_proje_url` | Vault | proje adresi (`https://<ref>.supabase.co`) |

  Vault kayıtları SQL Editor'den `vault.create_secret('<değer>', '<ad>')`
  ile yazılır. `SUPABASE_URL` ve gizli anahtar Supabase'in varsayılan
  ortamıdır (`delete-account` ile aynı).
- **Edge Function**: `verify_jwt = false` (`config.toml`); kapı sabit
  zamanlı karşılaştırılan `x-bildirim-secret`. Sıra: yöntem → sır →
  yapılandırma (`FIREBASE_SERVICE_ACCOUNT`, Supabase anahtarı) → OAuth
  token'ı (claim'den ÖNCE; alınamazsa iş kilitlenmesin) → döngü:
  `claim_notifications(50, '2 minutes')`, bütçe 60 sn, son parti doluysa
  yeniden claim. 8 eşzamanlı işçi; işçi yeni işe yalnızca bütçe içindeyse
  başlar (başlamayan iş kilit düşünce yeniden alınır, deneme artmaz).
  Her FCM isteği 10 sn zaman aşımı; iş, parti claim'inden 90 sn sonra kalan
  token'ları denemez (sonuç kilit dolmadan yazılsın). `gecerlilik_sonu`
  geçmişse göndermeden `suresi_doldu`. `complete_notification` false
  dönerse yalnızca loglanır. 429 ve yapılandırma sınıfı hata görülünce
  yeni işe başlanmaz. Loglar yalnızca iş id'si + kısa kod; token, gövde,
  sır yok.
- **Yanıtlar** (JSON `{code, message}`; 200'de sayaç):

  | HTTP | `code` | Anlam |
  |---|---|---|
  | 200 | — | `{alinan, gonderildi, hata, cihaz_yok, suresi_doldu}` |
  | 401 | `yetkisiz` | `x-bildirim-secret` uymuyor/yok |
  | 405 | `yontem` | POST değil |
  | 500 | `yapilandirma` | `BILDIRIM_CRON_SECRET`, servis hesabı ya da Supabase anahtarı eksik/bozuk (claim yok) |
  | 500 | `oauth` | FCM erişim token'ı alınamadı (claim yok) |
  | 500 | `claim` | kuyruk okunamadı |

- **FCM yanıt sınıflandırması** (`classifyFcmResponse`):

  | Durum | Sınıf | Token silinir mi |
  |---|---|---|
  | 200 | `basari` | — |
  | 404 / `UNREGISTERED`, `SENDER_ID_MISMATCH` | `gecersiz_token` | evet |
  | 400 `INVALID_ARGUMENT`, ihlal alanı `message.token` (ihlal bilgisi yoksa mesajda "registration token") | `gecersiz_token` | evet |
  | 400 diğer (yük hatası) | `istek` → hata | hayır |
  | 401, 403 (mismatch dışı), `THIRD_PARTY_AUTH_ERROR` | `yapilandirma` → hata, durdurur | hayır |
  | 429 / `QUOTA_EXCEEDED` | `gecici` → hata, durdurur | hayır |
  | 5xx, ağ, zaman aşımı | `gecici` → hata | hayır |

  `decideOutcome`: en az bir `basari` → `gonderildi`; hepsi `gecersiz_token`
  (ya da token listesi boş) → `cihaz_yok`; aksi `hata`, `p_hata` kısa kod
  (`fcm:UNAVAILABLE`, `fcm:http_401`, `ag`, `denenmedi`; virgülle). Geçersiz
  token'lar her üç sonuçta da `p_gecersiz_tokenlar` ile bildirilir. Hata
  denemeleri `complete_notification`'ın geri çekilmesine (1, 2, 4, 8 dk;
  5. hata kalıcı) tabidir.
- **Mesaj**: `notification {title: baslik, body: govde}`, `data` (`veri`
  değerleri string; obje/dizi JSON, null atlanır, FCM'in ayrılmış
  anahtarları atlanır), Android `priority: high`, `ttl` = `gecerlilik_sonu`
  − şimdi, `notification.channel_id` = `tur`; APNs `apns-expiration` =
  `gecerlilik_sonu` (unix sn), `apns-priority: 10`.
- **Android kanal adları** (B3 uygulamada AYNI adlarla kuracak):
  `paket_cikti`, `teslim_hatirlatma` (`bildirim_turu` değerleriyle aynı).
- **Testler**: `npx deno test supabase/functions/send-notifications/` ve
  `npx deno check supabase/functions/send-notifications/index.ts` (sınıflandırma,
  karar, data, ttl, mesaj, servis hesabı ayrıştırma, sabit zamanlı
  karşılaştırma, JWT imzası test anahtarıyla doğrulanır).
- **Deploy** (kullanıcı çalıştırır; sıra önemli):
  1. `npx supabase secrets set BILDIRIM_CRON_SECRET=<sır> FIREBASE_SERVICE_ACCOUNT=<json ya da base64>`
  2. `npx supabase functions deploy send-notifications --use-api`
  3. SQL Editor'de Vault'a iki kayıt: `bildirim_proje_url`,
     `bildirim_cron_secret` (ikincisi 1'deki sırla aynı)
  4. `npx supabase db push`
  5. SQL Editor'de `supabase/tests/postaci_check.sql` (ÖZET: 0 kaldı; Vault
     kontrolü 3. adım yapılmadan KALIR). Betik gerçek sırlara dokunmaz.
  6. Uçtan uca: token'lı test kullanıcısıyla favori işletmeye paket aç →
     `notification_outbox` satırı `gonderildi`; yanlış sırla `curl` → 401.
- **İzleme**: `select * from net._http_response order by created desc`
  (Edge Function yanıtı: durum kodu ve sayaç); `cron.job_run_details`
  (pg_cron çalıştırma günlüğü); `notification_outbox` `durum` /
  `son_hata` / `deneme_sayisi`; Dashboard → Edge Functions → Logs
  (`send-notifications: is=<id> sonuc=...`).

### Bildirimler (B3a: uygulama, Android)
Kaynak: `lib/features/notifications/` (`domain/`, `data/`, `presentation/`),
`lib/core/notifications/firebase_bootstrap.dart`; testler
`test/features/notifications/` (`fakes.dart`, `push_registration_test.dart`,
`permission_prompt_test.dart`, `sign_out_order_test.dart`). YAZILDI ve Android
emülatöründe Supabase modunda gerçek sunucuya karşı denendi (B4'te uçtan uca,
bkz. "Bildirimler (B4)"): izin sheet'i, token kaydı, çıkışta token silme,
arka planda ve ön planda bildirim (iki kanal) çalışıyor. Emülatörde arka plan
teslimi birkaç dakika gecikebilir (emülatör/FCM kaynaklı; sunucu kuyruğu
dakikalık). Fiziksel cihazda ve iOS'ta denenmedi. İlk `flutter build apk --debug`
Gradle önbelleği soğukken ~5–10 dk sürebilir. Dokunma yönlendirmesi B3b'de yazıldı
(bkz. "Bildirimler (B3b)").

- **Paketler**: `firebase_core`, `firebase_messaging` (17), `flutter_local_notifications`
  (23), `shared_preferences`. Android: `isCoreLibraryDesugaringEnabled` +
  `desugar_jdk_libs` (flutter_local_notifications şartı), manifest'te
  `POST_NOTIFICATIONS` ve varsayılan kanal meta-data'sı (`paket_cikti`).
  `compileSdk 37` / `-Xmx4G` değişmedi. Uygulama kimliği hâlâ
  `com.example.gida_app` (`google-services.json` ile uyumlu).
- **Etkin olma koşulu**: `initFirebaseIfNeeded()` yalnızca Android + `DATA_SOURCE=supabase`
  iken `Firebase.initializeApp` çağırır, hata verirse `false` döner (uygulama
  açılır). `main` sonucu `firebaseReadyProvider`'a, `SharedPreferences`'ı
  `sharedPreferencesProvider`'a verir (yalnızca push etkinken yüklenir).
  Etkin değilse (mock mod, iOS, testler) `pushServiceProvider` =
  `NoopPushService` (`isAvailable == false`): izin sorulmaz, token
  kaydedilmez, hiçbir şey çökmez.
- **Soyutlamalar** (testte ezilir; sahteler `test/features/notifications/fakes.dart`):
  `PushService` (`isAvailable, initialize, isPermissionGranted,
  requestPermission, getToken, deleteToken, onTokenRefresh,
  getInitialTapData, onNotificationTap`), `DeviceTokenRepository` (`register/unregister`;
  `SupabaseDeviceTokenRepository` → `register_device_token(p_token,
  p_platform: 'android')` / `unregister_device_token(p_token)`; GD001 →
  `PushException(noSession)`, 22023 → `invalidParameter`, bkz.
  `pushExceptionFromPostgrest`), `NotificationPermissionStore`
  (`notif_permission_asked`, cihazda kalıcı, kullanıcıya göre anahtarlanmaz).
- **FCM API notu**: `getToken/deleteToken/onTokenRefresh` firebase_messaging
  17'de deprecated (yenisi `register`/`onRegistered` FID döndürür). Postacı
  klasik kayıt token'ını (HTTP v1 `message.token`) beklediği için bilerek eski
  API kullanılır (`// ignore: deprecated_member_use`); paket yükseltilirken
  yeniden değerlendirilmeli.
- **Kanallar** (`NotificationChannels`): `paket_cikti` ("Paket çıktı") ve
  `teslim_hatirlatma` ("Teslim hatırlatması"), `Importance.high`; adlar
  sunucudaki `channel_id` ile birebir. `FirebasePushService.initialize` kanalları
  kurar. Ön planda gelen mesaj `FirebaseMessaging.onMessage` ile aynı
  kanalda yerel bildirim olarak gösterilir; data payload JSON olarak
  `payload`'a yazılır (dokununca B3b okur).
- **İzin akışı** (Android 13+; açılışta İSTENMEZ): `ref.maybeAskNotificationPermission(context)`
  (`notification_permission_prompt.dart`) iki yerde çağrılır: ilk (ya da
  yeniden) EKLEME sonrası `favorite_feedback.dart` (`_reportAdded`; çıkarma ve
  geri alma yolu sormaz) ve `OrderConfirmationScreen` açılınca (post-frame).
  Kalıcı bayrak sheet gösterilmeden ÖNCE yazılır: kabul, "Şimdi değil",
  kapatma, sistem izni reddi — hiçbirinde cihazda ikinci kez sorulmaz; izin
  zaten varsa sorulmaz. Sheet: `notification_permission_sheet.dart`
  ("Paketleri kaçırma", "Bildirimleri aç" / "Şimdi değil"). Sonradan izin
  Profil/sistem ayarlarından verilirse bir sonraki açılışta token kaydedilir.
- **Token yaşam döngüsü** (`PushRegistration.sync`, `pushSyncProvider`'ı
  `GidaApp` izler): açılışta (oturum hatırlanıyorsa) ve her girişte; izin
  VERİLMİŞSE `register` (her açılış, `son_gorulme` tazelensin), VERİLMEMİŞSE
  (ayarlardan kapatılmış olabilir) cihazın token'ı varsa `unregister`.
  `onTokenRefresh` izinliyse yeni token'ı kaydeder. Tüm hatalar (ağ, GD001)
  yutulur + `debugPrint`.
- **Çıkış**: `authRepositoryProvider` Supabase modunda `SupabaseAuthRepository`'yi
  `NotifyingAuthRepository` ile sarar; `signOut` sırası: `unregister` (oturum
  hâlâ geçerli) → FCM `deleteToken` → asıl çıkış; push adımları hata verse de
  çıkış her durumda tamamlanır. Profil ve ad ekranındaki çıkışlar bu yoldan
  gider. **Hesap silme**: `CurrentUser.deleteAccount`, repository başarısından
  sonra yalnızca yerel `deleteToken` çağırır (sunucu cascade siler).
- **Bilinen eksikler**: iOS yok. Firebase paketleri iOS'ta minimum iOS
  sürümü/Podfile ayarı gerektirebilir; iOS derlemesi denenmedi (mağaza
  hazırlığında APNs ile birlikte). Profil'deki bildirim tercihleri ekranı
  B3b'de sunucudaki `notification_settings`'e bağlandı. Fiziksel
  cihazda (emülatör dışında) denenmedi; emülatörde arka plan teslimi
  gecikebilir.

### Bildirimler (B3b: dokunma ve ayarlar)
Kaynak: `lib/features/notifications/domain/notification_route.dart`,
`presentation/providers/notification_tap_provider.dart`,
`notification_permission_status_provider.dart`,
`lib/features/profile/data/supabase_notification_settings_repository.dart`,
`profile/presentation/widgets/notification_permission_card.dart`; testler
`test/features/notifications/` (`notification_route_test.dart`,
`notification_tap_test.dart`, `notification_permission_card_test.dart`) ve
`test/features/profile/notification_settings_server_test.dart`. YAZILDI,
birim/widget testleri ağsız geçti; emülatörde Supabase modunda denendi ve
çalışıyor (B4: üç dokunma yolu, beyaz liste, ayarlar ekranı insert ve update
yolları; bkz. "Bildirimler (B4)"). Fiziksel cihazda ve iOS'ta denenmedi.

- **Rota beyaz listesi** (`safeNotificationRoute`, saf): data'daki `rota`
  yalnızca `/bag/<uuid>` ve `/order/<uuid>` ise geçer (tam eşleşme; sorgu,
  fragman, alt yol, dış adres, `/`, uuid olmayan id, string olmayan değer →
  null, yok sayılır). Dönen yol `AppRoutes.bag/order` ile yeniden üretilir
  (uuid küçük harfe çevrilir); ham girdi hiç kullanılmaz.
- **Üç dokunma yolu** (`PushService`): `getInitialTapData()` (kapalıyken;
  `getInitialMessage` sonra yerel bildirimin başlatma ayrıntısı),
  `onNotificationTap` (arka plan: `onMessageOpenedApp`; ön plan: yerel
  bildirim yanıtı, `payload` JSON; bozuk JSON atlanır). `lastForegroundData`
  kaldırıldı. No-op'ta `null` / boş akış.
- **Uygulama** (`notificationTapProvider`, `GidaApp` izler; push yoksa no-op):
  geçerli rota `pendingNotificationRouteProvider`'a yazılır. HAZIR = oturum
  var + (Supabase modunda) profil okundu ve ad dolu (router redirect'iyle
  aynı koşul). Hazırsa işletme modundaysa önce `switchToCustomer()`, sonra
  `router.push(rota)` (geri tuşu mevcut sekmeye döner) ve bekleyen silinir;
  hazır değilse bekler (oturum/profil değişince yeniden denenir). Çıkışta
  bekleyen rota silinir. Çift yönlendirme: aynı rota
  `notificationTapDedupeWindow` (2 sn, `clockProvider`) içinde ikinci kez
  gelirse yok sayılır; tüketilen rota bir daha uygulanmaz.
- **Ayarlar**: `SupabaseNotificationSettingsRepository` (`notification_settings`;
  satır yoksa `paket_cikti`/`teslim_hatirlatma` ikisi AÇIK; `saveSettings` →
  önce `update(paket_cikti, teslim_hatirlatma)` `eq user_id` + `select`; satır
  dönmezse `insert(user_id, ...)`; insert 23505 verirse bir kez daha update.
  `notification_settings`'e UPSERT KULLANILMAZ: `on conflict do update`
  `user_id`'yi de set eder, update yetkisi sütun bazlı (yalnızca iki sütun)
  olduğundan 42501 verir;
  hatalar `NotificationSettingsFailure`, Türkçe mesaj, SnackBar'da). Repo
  `isSupabaseModeProvider`'a göre seçilir, oturumla yeniden kurulur; iyimser
  güncelleme + geri alma `NotificationSettingsNotifier`'da aynen. "Kampanya
  ve duyurular" sunucuda karşılığı olmadığından Supabase modunda GİZLİ (mock
  modda ve "yakında" notu aynen). Mock mod değişmedi.
- **İzin kartı** (`NotificationPermissionCard`, ekranın üstü): durum
  `notificationPermissionStatusProvider` (`unavailable | granted | notAsked |
  denied`). Push yok / izin var → kart yok. Hiç sorulmadıysa "Bildirimleri
  aç": bayrağı yazar, sistem iznini ister, verilirse `PushRegistration.sync()`
  (token kaydı). Soruldu ve izin yoksa "Ayarları aç" (`appSettingsOpenerProvider`
  = `openAppSettings`, testte ezilir); uygulamaya dönünce (resumed) izin
  yeniden okunur, verilmişse token kaydedilir.
- Bilinen eksikler: fiziksel cihaz ve iOS denenmedi; kampanya tercihi hiçbir yerde saklanmıyor
  (Supabase'de gizli); bildirimde `tekil` kimlik olmadığından çift
  yönlendirme koruması zaman penceresine dayanır.

### Bildirimler (B4: emülatörde uçtan uca deneme)
B2a/B2b/B3a/B3b birlikte Android emülatöründe, Supabase modunda, gerçek
sunucuya karşı denendi ve ÇALIŞIYOR: izin sheet'i, token kaydı, çıkışta token
silme, "paket çıktı" (metin, TR saati, fiyat), günde bir bildirim sınırı
(`tekil_anahtar`), işletme bazlı bildirim kapalıyken bildirim gelmemesi,
"teslime 30 dk kaldı" hatırlatması (tam beklenen dakikada), ön planda
gösterim, üç dokunma yolu (kapalı / arka plan / ön plan), rota beyaz listesi,
Profil → Bildirimler ekranı (insert ve update yolları).
- Notlar: hot restart (R) kurulu APK'yı güncellemez; "kapalıyken dokunma"
  testi için `flutter run` yeniden çalıştırılmalı. Emülatörde arka plan
  teslimi birkaç dakika gecikebilir. "İptal sonrası hatırlatma yok" kuralı
  yalnızca kontrol betiğiyle (`notifications_check.sql`) sınandı, uygulamada
  denenmedi. Fiziksel cihaz ve iOS denenmedi.
- **Favoriler kartında bildirim zili**: işletme bazlı anahtar daha önce
  yalnızca "Bugün paket yok" kutusunda (`NoBagNotifyBox` anahtarı) vardı;
  paketi olan kartta yoktu. `FavoriteBellButton` (kalbin yanı, 44px,
  "Paket çıkınca bildirimi kapat/aç" etiketi; açıkken `notifications_active`
  primary, kapalıyken `notifications_off_outlined` inactive) her kartta
  görünür, `favorite_feedback.dart`'taki `setNotifyWithFeedback` ile iyimser
  güncelleme + hata SnackBar'ı; mock modda da çalışır. Anahtar ve zil aynı
  durumu (`item.notify`) paylaşır.

### Destek iletişimi
Kaynak: `lib/core/constants/support_constants.dart` (`SupportConstants.email`
= `kurtarapp.destek@gmail.com`, `mailSubject`; TEK yer, env gerekmez; marka
belli olunca alan adlı adrese geçilir, yalnızca bu satır değişir),
`features/profile/data/support_contact.dart`, `profile/presentation/widgets/
contact_section.dart` ("Bize ulaş", Yardım ekranında SSS'nin altında; mock ve
Supabase modunda aynı); test `test/features/profile/support_contact_test.dart`.
- Adres `SelectableText`; "Kopyala" panoya yazar ("Adres kopyalandı");
  "E-posta gönder" `launchUrl(mailto)` açar. Açılamazsa ya da istisna olursa
  adres panoya kopyalanır ("E-posta uygulaması açılamadı, adres kopyalandı").
- `mailto`: konu "Destek talebi"; gövde üstte kullanıcının yazacağı boş alan,
  altta YALNIZCA "Uygulama sürümü: 1.0.0 (3)" ve "Platform: Android 14" /
  "iOS 17.4" (okunamazsa yalnızca "Android"/"iOS"). KVKK: telefon, ad, konum,
  sipariş, kullanıcı kimliği, cihaz modeli ASLA. Boşluklar `%20` (`+` değil).
- Paketler sabitlenmiş (`^` yok): `package_info_plus` 10.2.2 (sürüm),
  `device_info_plus` 13.3.0 (OS sürümü). Testte `appVersionProvider`,
  `platformLabelProvider`, `mailLauncherProvider` ezilir.

### Hata takibi (Crashlytics)
Kaynak: `lib/core/crash/` (`crash_reporter.dart`: soyut `CrashReporter` +
`NoopCrashReporter`; `firebase_crash_reporter.dart`; `expected_errors.dart`:
`isExpectedError`; `crash_reporting.dart`: `reportUnexpected`,
`installCrashHandlers`, `crashTestEnabled`; `crash_providers.dart`:
`crashReporterProvider`, `crashIdentityProvider`), kurulum
`initCrashReportingIfReady` (`core/notifications/firebase_bootstrap.dart`);
testler `test/core/crash/`. Yalnızca Android; iOS yapılandırılmadı.
- **Ne zaman açık**: yalnızca Firebase başladıysa (Android + `DATA_SOURCE=supabase`)
  VE release derlemesinde (`kReleaseMode`) ya da debug'da `CRASH_TEST=true`
  ile. Mock mod, iOS, testler, debug/profile → `NoopCrashReporter`, toplama
  kapalı. Native taraf `AndroidManifest.xml`'deki
  `firebase_crashlytics_collection_enabled = false` ile varsayılan KAPALI
  başlar (erken native çökmeler de debug/mock'ta toplanmaz); yalnızca
  Dart'taki `setCrashlyticsCollectionEnabled(kReleaseMode || crashTestEnabled)`
  açar. Firebase/Crashlytics başlamazsa uygulama yine açılır. Gradle:
  `com.google.firebase.crashlytics` eklentisi (`settings.gradle.kts`,
  `app/build.gradle.kts`).
- **Ölümcül / ölümcül olmayan ayrımı**: `FlutterError.onError` →
  `recordFlutterError` (ölümcül DEĞİL; framework hatası, uygulama devam
  eder). `PlatformDispatcher.instance.onError` (yakalanmamış asenkron hata) →
  `recordError(fatal: true)`. `reportUnexpected` ile elle raporlananlar
  ölümcül değildir. Yakalayıcılar önceki `FlutterError.onError`'ı çağırır
  (debug konsolunda hata görünür).
- **Raporlanmaz** (`isExpectedError`; kullanıcıya zaten mesajla gösterilen
  beklenen hatalar): `AuthFailure`, `OrderException`, `PickupException`,
  `BagWriteException`, `BagDraftException`, `ApplicationException`,
  `AccountDeletionException`, `EarningsForbiddenException`,
  `FavoritesFailure`, `NotificationSettingsFailure`, `PaymentException`,
  `PushException`; ağ (`IOException`, `TimeoutException`,
  `AuthRetryableFetchException`, `http.ClientException`); `PostgrestException`
  kodları GA001/GB001/GD001/42501 (oturum/yetki); `FunctionException`
  401/409. **Raporlanır**: GA007 ve 22023 (programlama hatası), eşlenmeyen
  diğer `PostgrestException`/`FunctionException`, `FormatException`
  (bilinmeyen `sonuc`), `StateError`, `TypeError` vb. Yeni beklenen hata türü
  eklenince `isExpectedError`'a da eklenir.
- **Elle raporlama**: kullanıcıya genel hata mesajı gösteren `catch`'lerde tek
  yardımcı `reportUnexpected(error, stack, 'sabit_neden')` (beklenenleri kendisi
  eler, asla fırlatmaz): ödeme/sipariş (`checkout_sheet`), iptal
  (`order_confirmation_screen`), puan (`past_order_tile`), işletme yoklaması
  (`watchMyBusinesses`). Bilerek yutulan push/ağ gürültüsüne eklenmez.
- **KVKK**: raporlara kişisel veri GİRMEZ. `crashIdentityProvider` yalnızca
  `setUserIdentifier(<Supabase kullanıcı uuid>)` ve özel anahtarlar
  `app_mode` (`musteri`|`isletme`) ile `screen` (go_router yol ŞABLONU,
  örn. `/bag/:id`; parametre/uuid yok) yazar. Telefon, ad, e-posta, konum,
  teslim kodu/QR, token ASLA. Oturum kapanınca (çıkış, hesap silme, oturum
  bitişi) tanımlayıcı temizlenir. `reason` metinleri sabittir. Aydınlatma
  metnine Crashlytics eklenmeli (bkz. "Bilinen eksikler").
- **Nasıl denenir**: `flutter run --dart-define-from-file=env/dev.json
  --dart-define=CRASH_TEST=true` (Android + `DATA_SOURCE=supabase`). Giriş
  yapılmış olmalı. İlk kare çizilip oturum açık, router giriş/yükleniyor
  ekranından çıkınca (`crashTestProvider`, `GidaApp` izler; kimlik ve
  `app_mode`/`screen` anahtarları yazıldıktan SONRA) tek seferlik ölümcül
  olmayan "Crashlytics deneme hatası" gönderilir; Firebase Console →
  Crashlytics'te User ID ile `app_mode`/`screen` anahtarlarıyla görünür
  (birkaç dakika gecikebilir). Önceden hata `main`'de `runApp`'ten önce
  gönderildiği için anahtarsız çıkıyordu (Crashlytics özel anahtarları rapor
  anındaki değerle ekler). Testler: `test/core/crash/crash_test_provider_test.dart`. `crashTestEnabled`
  `const` ve `!kReleaseMode` olduğundan release derlemesine girmez. Fiziksel
  cihazda ve gerçek release'te denenmedi.
- Prod: ayrı Firebase projesi (bkz. "Yayın derlemesi"); Crashlytics ona bağlanır.
  Dart kodu şimdilik obfuscate edilmiyor; edilirse `--split-debug-info` sembolleri
  Crashlytics'e yüklenmeli.

İstemci modelleri: `Business` ve `BusinessMember` (`business/domain`), `Bag` (`bag/domain`;
`businessId` ile işletmeye bağlı, liste/detay için işletme adı, kategori,
adres, konum, puan ve mesafeyi de taşır — yakınlık RPC'si birleştirip döndürür),
`Order` (`orders/domain`), `FavoriteBusiness` (`favorites/domain`, ekran modeli).

## İş kuralları
- Paket içeriği sürprizdir; işletme sadece genel açıklama yazar. Bu bilgi
  kullanıcıya detay ekranında açıkça gösterilir.
- Ödeme uygulama içinde yapılır (iyzico veya PayTR pazar yeri / alt üye işyeri
  modeli). Şimdilik ödeme adımı sahte (mock) çalışır, gerçek entegrasyon sonra
  eklenecek. Şemada teslimde ödeme (`odeme_yontemi = teslimde`) seçeneği de
  var; arayüzü henüz yok.
- Para hareketiyle ilgili her mantık (kazanç, komisyon, iade) `durum`a değil
  `odeme_durumu`na bakar (`odendi` = aktif rezervasyon, para alındı demek değil).
- Her işletmenin kaydında komisyon oranı (`commission_rate`) ve ücretsiz dönem
  bitiş tarihi (`free_until`) tutulur. İşletmenin katıldığı tarihten itibaren ilk
  ay komisyon %0'dır. Her siparişte o anki komisyon oranı siparişe kaydedilir.
- Sipariş durumları: `odendi`, `teslim_edildi`, `iptal_musteri`, `iptal_isletme`,
  `gelmedi`.
- Müşteri, teslim başlangıcından 2 saat öncesine kadar ücretsiz iptal edebilir;
  iptalde paket tekrar satışa açılır (`kalan_adet` +1).
- İşletme iptal ederse ücret iade edilir. Müşteri gelmezse ücret iade edilmez.
- Gelmedi parası İŞLETMEYE ödenir: müşteri online ödeyip gelmezse tutar,
  komisyon düşülerek işletmenin kazancına sayılır. Kazanç = `odeme_durumu =
  alindi` olan `teslim_edildi` + gelmedi siparişleri. Teslimde ödemeli
  gelmedi'de para alınmadığı için kazanç yoktur. İptaller sayılmaz.
- İşletme, satış başladıktan (ilk sipariş) sonra paketin fiyatını ve teslim
  saatlerini değiştiremez; adet artırabilir, açıklamayı düzeltebilir. Paket
  yalnızca bugün için açılır.
- Teslim kodunda sipariş başına 5 yanlış deneme → 15 dakika kilit.
- Rezervasyon, teslim bitişinden 30 dakika öncesine kadar açıktır.
- Bir kullanıcı aynı işletmenin aynı günkü paketlerinden en fazla 2 adet alabilir.
- Detay ekranında alerjen uyarısı bulunur: içerik sürpriz olduğu için alerjisi
  olanlar işletmeye danışmalıdır.
- Teslim: kullanıcı QR kod + 6 haneli kod gösterir, işletme okutur, sistem
  doğrular ve siparişi `teslim_edildi` yapar. Teslimden sonra 1-5 yıldız puan
  istenir.

## Teslim QR'ı
- İçerik: `gidaapp:order:<orderId>:<pickupCode>` (ör.
  `gidaapp:order:order-7:418207`). Üretme/çözme yalnızca
  `orders/domain/pickup_qr.dart` (`PickupQr.encode/parse`); `Order.qrPayload`
  bunu kullanır. Sipariş id'si `:` içermez, kod tam 6 rakam.
- QR yalnızca siparişi bulmaya yarar; doğrulama istemcide değil, Supabase
  `verify_pickup` RPC'sinde yapılır (üyelik, kod, işletme, gün, durum ve
  `durum = 'odendi'` koşullu tek UPDATE). QR → `p_order_id` + `p_kod`; elle
  kod → yalnızca `p_kod` (bkz. "İşletme RPC'leri").

## Kritik kurallar
- `kalan_adet` düşürme işlemi atomik olmalı: Supabase RPC (PostgreSQL fonksiyonu)
  içinde `UPDATE bags SET kalan_adet = kalan_adet - 1 WHERE id = $1 AND kalan_adet > 0`
  ve etkilenen satır sayısını kontrol et. Asla istemci tarafında hesaplama yapma.
- Row Level Security (RLS) tüm tablolarda açık olmalı. İşletme yalnızca kendi
  paketlerini/rezervasyonlarını görebilir.
- Şema değişikliği yalnızca yeni migration ile: `npx supabase migration new <ad>`
  → `supabase/migrations/`. Gönderilmiş (push edilmiş) migration düzenlenmez;
  düzeltme yeni migration'la yapılır. Yerel Docker yok: veritabanı komutları
  hep `--remote` ile çalışır. `supabase db push`'u kullanıcı çalıştırır;
  Claude çalıştırmaz.
- Fonksiyonlar `set search_path = ''` ile ve nesne adları şemayla yazılır
  (`public.`, `extensions.`); security definer fonksiyonların `execute`
  yetkisi gerekmedikçe `anon`/`authenticated`'dan alınır.
- plpgsql `RETURN QUERY`'de her sütun dönüş tipindeki karşılığına açıkça
  cast edilir (`v.puan::numeric(3,2)`): eşleşme typmod dahil birebir
  aranır ve fonksiyon/görünüm sonuçları typmod'u kaybeder.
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

## Mevcut durum (13.11.2026)
Supabase geçişi TAMAMLANDI: tüm migration'lar (şema, RLS, okuma RPC'leri, 6a, 7a, 8a) push edildi, kontrol betiklerinin hepsi geçti, `delete-account` deploy edildi, cron işleri aktif; uygulama emülatörde Supabase modunda uçtan uca denendi (bkz. "Supabase geçişi" bölümü). Varsayılan mod hâlâ mock (`DATA_SOURCE`); ödeme mock.
Bildirimler B2a (veritabanı: token'lar, ayarlar, kuyruk, "paket çıktı" trigger'ı, `teslim-hatirlatma` işi, postacı RPC'leri; migration `20261113183812_bildirimler`) push EDİLDİ, `notifications_check.sql` 0 KALDI; B2b (postacı: `send-notifications` Edge Function + `bildirim-gonder` cron işi + Vault'tan okuyan tetikleyici; migration `20261113232135_bildirim_postaci`) push/deploy EDİLDİ, Vault sırları ve Edge Function secret'ları (`BILDIRIM_CRON_SECRET`, `FIREBASE_SERVICE_ACCOUNT`) tanımlı, `postaci_check.sql`, `account_jobs_check.sql` ve `business_rpcs_check.sql` 0 KALDI, cron işleri `teslim-hatirlatma` ve `bildirim-gonder` aktif, yanlış sırla 401 testi geçti; B3a (Dart, Android: paketler, kanallar, bağlamlı izin, token kaydı/silme, ön plan bildirimi) ve B3b (dokununca yönlendirme, ayarların `notification_settings`'e bağlanması, izin kartı) yazıldı; B4'te B2a/B2b/B3a/B3b emülatörde Supabase modunda uçtan uca denendi ve çalışıyor: izin sheet'i, token kaydı, çıkışta token silme, paket çıktı (metin, TR saati, fiyat), günde bir sınırı, işletme bazlı bildirim kapalıyken bildirim yok, 30 dk hatırlatma (tam beklenen dakikada), ön planda gösterim, üç dokunma yolu, beyaz liste, ayarlar ekranı (insert ve update yolları); Favoriler kartına işletme bazlı bildirim zili eklendi (bkz. "Bildirimler (B4)"). Hot restart kurulu APK'yı güncellemez (kapalıyken dokunma testi için `flutter run` yeniden); emülatörde arka plan teslimi birkaç dakika gecikebilir; iptal sonrası hatırlatma yok kuralı yalnızca kontrol betiğiyle sınandı; fiziksel cihaz ve iOS denenmedi.
Hata takibi: Firebase Crashlytics eklendi (Android, yalnızca release ve `CRASH_TEST`; bkz. "Hata takibi (Crashlytics)"); gerçek cihazda/release'te denenmedi.
Harita: karolar OSM'den Stadia Maps'e taşındı (14.11.2026; `STADIA_API_KEY`, 100 MB önbellek, her zaman görünen attribution; anahtarsız karo yok, bkz. "Harita (Stadia)"); gerçek anahtarla emülatörde/cihazda denenmedi.
Aşağıdaki "Tamamlananlar" listesi mock modun özelliklerini anlatır (ayrıntı için ilgili feature'ın koduna ve testlerine bak):
- Uygulama iskeleti: Riverpod, go_router, "Nane ve mercan" teması (Nunito gömülü),
  5 sekmeli alt bar (Keşfet, Ara, Siparişlerim, Favoriler, Profil).
- Keşfet: konum başlığı, aktif sipariş kartı, kategori filtresi, yakındaki/yeni paketler.
- Paket detayı (`/bag/:id`): sürpriz/alerjen uyarısı, yol tarifi, tükendi/kapandı durumları.
- Rezervasyon ve ödeme (mock): ödeme özeti paneli, `OrderActions.checkout`
  (önce ödeme, sonra sipariş; sipariş oluşmazsa iade), sipariş onayı (`/order/:id`)
  QR + 6 haneli kod, onay diyaloglu iptal.
- Siparişlerim (Aktif/Geçmiş), puanlama, "gelmedi" hesabı (`MockOrderRepository._resolve`).
- Favoriler: İŞLETME bazlı, iyimser güncelleme, bildirim anahtarı (yalnızca tercih).
- Ara: `SearchFilters` + `searchBags` (yan etkisiz), liste ve harita (flutter_map + Stadia Maps).
- Konum: `core/location/` (cihaz konumu) + `locationPreferenceProvider` /
  `activeLocationProvider` (semt seçimi); mesafe modelde tutulmaz, `distanceKmProvider`.
- Profil ve alt sayfaları (bilgiler, ödeme, konum, bildirimler, yardım, yasal),
  hesap silme, "İşletme sahibi misin?" kartı.
- İşletme modu: başvuru (3 adım, IBAN mod-97), panel (`/business`), paket aç/düzenle,
  QR okutma + elle kod ile teslim doğrulama (`OrderRepository.verifyPickup`,
  hata sırası `pickup_exception.dart`), kazanç ve komisyonsuz dönem.
- Veri: tek mock kaynak, müşteri ve işletme tarafı AYNI nesneleri paylaşır
  (`MockBusinessRepository`, `MockBagRepository`, `MockOrderRepository`,
  `MockPaymentService`, `MockUserRepository`). `user-1` "Moda Fırını"nın (`biz-1`) sahibi.
  Testlerde `mockBagRepositoryProvider`, `mockBusinessRepositoryProvider`,
  `orderRepositoryProvider` ezilir.
- Saat: uygulama saati Türkiye saatidir (sabit UTC+3), `clockProvider` →
  `turkeyNow()`; `DateTime.now()` yalnızca `core/utils/turkey_time.dart` içinde.
  Zamana bağlı ekranlar `minuteClockProvider`'ı, "bugünkü" veriyi çeken
  provider'lar `currentDayProvider`'ı izler (gece açık kalan ekranda eskimiş
  önbellek hatası bu yüzden önlenir; regresyon testi `bag_sale_status_test.dart`).
- Ortak parçalar: `core/widgets/` (onay diyaloğu, boş durum, kesik çizgili çerçeve,
  form alanı), `core/map/`, `core/utils/` (formatters, geo, turkey_time, turkish_text).
- Testler: repository'ler, iş kuralları, ekran ve uçtan uca akışlar (487 test, auth, Supabase eşleyici ve bildirim testleri dahil;
  tüm paket ~110 sn, derleme dahil; 300 sn timeout yeterli).

Supabase iskeleti (yalnızca bağlantı): `supabase_flutter` ekli; `AppConfig`
(`core/config`) `DATA_SOURCE` (mock|supabase, varsayılan mock), `SUPABASE_URL`,
`SUPABASE_PUBLISHABLE_KEY` değerlerini `--dart-define-from-file=env/dev.json` ile okur
(örnek: `env/dev.example.json`; gerçek `env/*.json` git'e girmez). `core/supabase/`:
`initSupabaseIfNeeded`, `supabaseClientProvider` (mock modda StateError), `dataSourceProvider`.
İlk şema migration'ı yazıldı (`supabase/migrations/*_init_schema.sql`: tablolar,
enum'lar, kısıtlar, indeksler, iki trigger). RLS politikaları ve tablo/sütun
yetkileri yazıldı (`*_rls_policies.sql`, kontrol: `supabase/tests/rls_check.sql`);
Okuma RPC'leri ve görünümleri yazıldı (`*_read_rpcs.sql`, kontrol:
`supabase/tests/read_rpcs_check.sql`). Sipariş RPC'leri (Aşama 6a) yazıldı
(`*_order_rpcs.sql`: `create_order`, `cancel_order`, `my_orders`, `orders.adet`;
kontrol: `supabase/tests/order_rpcs_check.sql`; bkz. "Sipariş RPC'leri");
push edildi, kontrol betiği geçti; Dart tarafına 6b'de bağlandı.
Repository provider'ları: auth, kullanıcı (`users`), paket ve işletme OKUMA,
favoriler ve müşteri sipariş akışı Supabase'e bağlı (`isSupabaseModeProvider`
ile seçilir); ödeme ve işletme paneli hâlâ mock (aşağıya bak).

Aşama 5a (paket/işletme okuma): `SupabaseBagRepository` (`nearby_bags`,
`search_bags` RPC'leri, `bag_listings` görünümü; sütunlar açık:
`bagListingColumns`), `SupabaseBusinessRepository` (`business_listings`).
Saf eşleyiciler `bag/data/bag_row_mapper.dart` (`bagFromRow`,
`timestamptzToTurkey`: timestamptz → `toTurkeyTime`, cihaz saat dilimine
bağlı `.toLocal()` KULLANILMAZ), `bag/data/search_rpc_params.dart`
(`SearchFilters` → RPC parametreleri) ve `business/data/business_row_mapper.dart`.
`BagRepository`: `getNearbyBags({GeoPoint? location})` (Supabase'de zorunlu,
yarıçap 10 km), `searchBags(filters, location:, now:)`, `getBagById` (uuid
olmayan id → null). Mesafe hâlâ istemcide (`distanceKmProvider`).
Henüz bağlanmamış Supabase özellikleri `SupabaseNotConnectedException`
(`core/supabase/`) fırlatır (7b-2 sonrası kullanan kalmadı; sınıf duruyor).

Aşama 6b (müşteri sipariş akışı): `SupabaseOrderRepository`
(`orders/data/`; `orderRepositoryProvider` `isSupabaseModeProvider`'a göre
seçer, oturum değişince yeniden kurulur).
- `createOrder` → `create_order` (`p_adet`, `p_odeme_yontemi: 'online'`,
  `p_odeme_id` = mock ödemenin id'si); dönen id ile `my_orders(p_order_id)`
  çağrılıp tam `Order` okunur. `cancelOrder` → `cancel_order`, sonra aynı
  okuma. `getActiveOrders/getPastOrders/getOrderById` → `my_orders`
  (`p_aktif` true/false, `p_order_id`); uuid olmayan id (22P02) → `null`.
  `rateOrder` → `reviews` insert (`order_id`, `puan`); puan aralık dışı ağa
  çıkmadan `ArgumentError`; 23505 → `AlreadyRatedException`, 42501 →
  `OrderNotRateableException`, 22P02 → `OrderNotFoundException`, 23514 →
  `ArgumentError`.
- Satır eşleme saf: `order_row_mapper.dart` (`orderFromRow`: durum için
  `gorunen_durum`; zamanlar `timestamptzToTurkey`; kod `teslim_kodu`; puan).
  `my_orders` müşteri adı ve komisyon döndürmez: `customerId` oturumdaki
  kullanıcı, `customerName` boş, `commissionRate` 0 (müşteri ekranları
  okumaz; işletme paneli 7'de kendi RPC'sini kullanacak).
- Hata eşleme saf: `orderExceptionFromPostgrest` (GA002/GA003 →
  `BagNotFoundException`, GA004 → `ReservationClosedException`, GA005 →
  `SoldOutException(remaining: detail.kalan_adet)`, GA006 →
  `LimitExceededException(alreadyOrdered: detail.onceki_adet)`, GA008 →
  `OrderNotFoundException`, GA009 → `OrderNotActiveException`, GA010 →
  `CancellationClosedException`). Eşlenmeyen kodlar (GA001, GA007, 22023,
  42501, ağ) `PostgrestException` olarak yükselir; `orderErrorMessage`
  genel mesaj verir. 22P02: `createOrder`'da `BagNotFoundException`,
  `cancelOrder`'da `OrderNotFoundException`. `detail` eksik/bozuksa 0.
- `OrderActions.checkout`: önce mock ödeme, sonra sipariş; sipariş HER hatada
  (yalnızca `OrderException` değil; ağ/beklenmedik sunucu hatası dahil)
  mock iade edilir. Ağ hatasında istek sunucuya ulaşmış olabilir (sipariş
  oluşmuş, yanıt kaybolmuş): bu belirsizlik gerçek ödemede sunucu tarafı
  akışla (webhook) çözülecek. Sipariş/iptal sonrası `activeOrders`,
  `pastOrders`, paket detayı, `nearbyBags` ve favori paketleri yenilenir
  (kalan adet hemen güncellenir).
- İşletme tarafı Aşama 7'de bağlandı: panel 7b-1, `verifyPickup` ve başvuru
  7b-2 (bkz. ilgili bölümler). İşletme moduna Supabase'de, `make_owner_dev.sql`
  ile üye yapılmış kullanıcıyla girilebilir.
- Birim testleri ağsızdır (`test/features/orders/supabase_order_repository_test.dart`,
  `http` `MockClient`); gerçek veritabanına karşı emülatörde uçtan uca
  denendi (sipariş, iptal, puan çalışıyor; `create_order`/`cancel_order`
  dönüşleri beklendiği gibi).
- Test timeout kuralı (300 sn) korundu: tüm paket ~110 sn sürüyor, kural hâlâ
  yetiyor; yalnızca soğuk derlemede (ilk `flutter analyze` ~3 dk) sınıra
  yaklaşılabilir.

Aşama 7b-1 (işletme paneli): `SupabaseBusinessRepository` (`my_businesses`:
`getMyBusinesses/getBusiness/getMyBusiness`; `business_follower_count`),
`SupabaseBusinessOrderRepository(client)` (`business_orders`,
`business_earnings`), `SupabaseBusinessBagRepository` (`bags` insert/update
doğrudan, sütunlar açık; `add_bag_quantity`; `bag_listings` okuması). Mod
`isSupabaseModeProvider` ile seçilir (`business_panel_providers.dart`).
- Eşleyiciler saf: `myBusinessFromRow` (`business_row_mapper.dart`; çalışanda
  null alanlar → komisyon 0, `freeUntil` null), `businessOrderFromRow` ve
  `earningsFromRow` (`business_order_row_mapper.dart`; `gorunen_durum`, kısa
  müşteri adı, kod/kimlik/adres yok → nötr), hata eşleme
  `bagWriteExceptionFromPostgrest` (`business_error_mapper.dart`: GB002/42501
  → `NotBusinessMemberException`, GB008 `BusinessNotApprovedException`, GB009
  `BagDayException`, GB010 `BagEndInPastException`, GB011
  `BagLockedAfterSaleException`, GB012 `BagNotFoundForBusinessException`;
  hepsi `BagWriteException` ailesi, `message` Türkçe; GB001/22023 olduğu gibi
  yükselir). GB003 → `EarningsForbiddenException`.
- `watchMyBusinesses`: Realtime YOK (`my_businesses` RPC'dir, yayın kurulmadı;
  üyelik/durum değişikliği nadir). Hemen okur; `beklemede` işletme varken 30 sn'de
  bir yoklar, değişimde yayar, bekleyen kalmayınca durur.
- Kazanç istemcide hesaplanmaz: `BusinessEarnings` (teslim ve gelmedi
  `EarningsLine`'ları ayrı) `business_earnings`'ten gelir; `BusinessOrderRepository.getEarnings`.
  Mock `computeEarnings` (`business_stats.dart`) aynı kuralı uygular.
- Rol: `activeMembershipProvider` / `isBusinessOwnerProvider` (okunana kadar
  false). Panel kazanç kartını yalnızca sahibe kurar; çalışanda kazanç çağrısı
  yapılmaz; sahipte GB003 gelirse kart sessizce gizlenir.
- Form: satış başladıysa (`soldCount > 0`) fiyat ve saat alanları pasif + not;
  `BagWriteException` mesajı SnackBar'da gösterilir.
- Mock'u sunucuya hizalayan düzeltmeler: onay komisyonu değiştirmez
  (`Business.defaultCommissionRate` = 0,15, başvuruda yazılır); `addMonths`
  (`turkey_time.dart`) ay sonuna sıkıştırır (31 Oca + 1 ay = 28 Şub; Postgres
  `interval '1 month'` gibi); gelmedi kazanca dahil; mock `updateBag` satış
  sonrası fiyat/saat değişikliğinde `BagLockedAfterSaleException`.
- Kalan farklar: sunucu "günde 1 paket"i zorlamaz, istemci `publishBag`
  `StateError` ile sınırlar. Birim testleri ağsız
  (`supabase_business_test.dart`, `mock_business_rules_test.dart`); panel,
  adet ekleme ve kazanç gerçek veritabanına karşı emülatörde denendi.

Aşama 7b-2 (teslim doğrulama ve başvuru):
- `SupabaseOrderRepository.verifyPickup` → `verify_pickup`. QR içeriği
  `PickupQr.parse` ile çözülür: QR → `p_order_id` + `p_kod`; elle giriş →
  yalnızca `p_kod` (`p_order_id` hiç gönderilmez; kod `trim`lenir). Biçimi
  bozuk QR/kod ağa çıkmaz (`PickupCodeNotFoundException()`, sunucu da bunu
  deneme saymaz); QR'daki id uuid değilse (22P02) aynı istisna. `allowEarly`
  → `p_erken_izin`.
- Saf eşleyici `orders/data/pickup_result_mapper.dart`
  (`orderFromPickupResult`): `teslim_edildi` → `Order` (kod/müşteri kimliği/
  adres yok, `createdAt` = teslim başlangıcı, zamanlar Türkiye saati);
  diğer `sonuc`lar `pickup_exception.dart` türlerine; bilinmeyen `sonuc` →
  `FormatException`. `kod_bulunamadi` → `PickupCodeNotFoundException(
  remainingAttempts: kalan_deneme)`; hakkı bitiren yanlış denemede
  (`kilit_bitis` dolu) ve `kilitli`'de → `PickupLockedException(until)`.
  GB002/42501 → `NotBusinessMemberException` (`BagWriteException` ailesi),
  GB001 olduğu gibi yükselir.
- Mesajlar (`pickup_error_message.dart`): "Kod hatalı. X deneme hakkın
  kaldı." (kalan hak biliniyorsa; yoksa "Bu kodla bir sipariş bulunamadı.");
  "Çok fazla yanlış deneme. HH:MM'den sonra tekrar dene." (saat ekli:
  `Formatters.timeWithAblative`). Erken teslim akışı değişmedi: ekran
  `PickupTooEarlyException`'ı yakalar, onayda aynı girdiyle `allowEarly: true`
  çağırır. `PickupActions.verify` yalnızca başarıda işletme siparişleri,
  kazanç, paket ve müşteri sipariş provider'larını yeniler.
- Mock `verifyPickup` sunucuyla aynı deneme kuralını uygular: sipariş başına
  5 yanlış, siparişe bağlanamayanlar (bulunamayan kod/id, elle kod) işletme
  başına 10, pencere 15 dk (mock saatiyle); kilitliyken doğru kod da reddedilir.
- `SupabaseBusinessRepository.apply` → `apply_business` (`p_kategori` =
  `BagCategory.name`; `userId` yok sayılır); dönen id ile `my_businesses`
  okunur. Hatalar `domain/application_exception.dart`: GB005 `detail.alan` →
  `ApplicationFieldException(ApplicationField)` (alan başına Türkçe mesaj ve
  adım), GB006 `neden` → `ApplicationPendingException` /
  `ApplicationRateLimitException`; eşleme `applicationExceptionFromPostgrest`
  (`business_error_mapper.dart`; `detail` JSON metni ya da harita).
  Bilinmeyen alan/neden ve diğer kodlar olduğu gibi yükselir. Mock `apply`
  bu hataları fırlatmaz.
- Başvuru ekranı: alan hatasında ilgili adıma döner ve mesajı alanın altında
  (`errorText`; kategori için `categoryError`, konum için harita altı not)
  gösterir; kullanıcı alanı değiştirince hata kalkar. GB006 mesajı alttaki
  hata satırında. Başvuru sonrası "Başvurun alındı" ve `watchMyBusinesses`
  yoklaması 7b-1'deki gibi; onay `supabase/admin/isletme_onay.sql` ile.
- Birim testleri ağsız (`http` `MockClient`;
  `supabase_pickup_test.dart`, `supabase_apply_test.dart`,
  `application_server_errors_test.dart`, mock kilit testleri
  `pickup_verification_test.dart`). `verify_pickup` bileşik tipinin PostgREST
  `rpc`'de tek JSON nesnesi döndüğü varsayımı gerçek istekle doğrulandı
  (elle kodla teslim emülatörde çalışıyor).

Aşama 5b (favoriler): `SupabaseFavoritesRepository` (`favorites` tablosu,
sütunlar açık: `favoriteColumns`; `getFavorites` tek sorgu; `toggleFavorite`
önce `delete ... returning`, satır dönmezse `insert`, çift kayıt 23505 yok
sayılır; `setNotify` yalnızca `bildirim` günceller). Hatalar `FavoritesFailure`
(Türkçe mesaj; RLS 42501 → "Bu işletme şu an favorilere eklenemiyor.",
`favorites_failure.dart`). Kalp/anahtar çağrıları `favorite_feedback.dart`
(`WidgetRef.toggleFavoriteWithFeedback` vb.) ile hatada SnackBar gösterir;
iyimser güncelleme/geri alma `FavoritesNotifier`'da aynen. Favoriler ekranı
artık `nearbyBagsProvider`'a BAĞLI DEĞİL: `favoriteBusinessListProvider`
(`BusinessRepository.getBusinessesByIds` → `business_listings` `id in`) ve
`favoriteTodayBagsProvider` (`BagRepository.getTodayBagsOfBusinesses` →
`bag_listings` `business_id in` + `bugun = true`; yarıçap dışındaki favorinin
paketi de görünür). Sorgulanan id kümesi oturumda görülenlerin birleşimidir
(geri al/bildirim anahtarı yeniden sorgu atmaz). Not: favoriden çıkarınca
satır silindiği için Supabase'de "Geri al" ile dönen işletmenin eski
bildirim tercihi korunmaz (varsayılan açık); mock'ta korunur. Testler ağsız:
`http` paketinin `MockClient`'ı ile sahte HTTP (`http` dev bağımlılığı).

Aşama 4 (telefonla giriş, OTP) yazıldı — `DATA_SOURCE=supabase` iken gerçek:
- `features/auth/`: `AuthRepository` (soyut: `currentUser` senkron,
  `authStateChanges`, `sendOtp(e164)`, `verifyOtp`, `signOut`; hatalar
  `AuthFailure`), `MockAuthRepository` (hep `user-1` ile girişli, çıkış etkisiz),
  `SupabaseAuthRepository` (`signInWithOtp`, `verifyOTP` type sms; açılışta
  kalıcı oturum senkron okunur). `authRepositoryProvider` `dataSourceProvider`'a
  göre seçer; `authUserProvider` kimliği tutar. Kimlik sınıfı `SignedInUser`
  (`AuthUser` supabase_flutter ile çakışır).
- Akış: `/giris` (telefon, +90 sabit, `5XX XXX XX XX`, Supabase'e E.164
  `+905...`) → `/giris/kod` (6 hane, 60 sn yeniden gönderme, Türkçe hata
  mesajları) → `/giris/ad` (yalnızca `users.ad` boşsa). Telefon biçimi
  yardımcıları `core/utils/phone_number.dart` (`PhoneNumber`); Supabase telefonu
  '+' olmadan saklar, gösterimde `PhoneNumber.display`.
- Router redirect (`app_router.dart`): oturum yok → `/giris`; oturum var →
  giriş ekranlarından uygulamaya; ad boş → `/giris/ad`; Supabase modunda profil
  okunurken `/yukleniyor`. Mod, oturum ve profil değişince router yenilenir;
  çıkışta uygulama modu müşteriye döner. Mock modda redirect hiçbir şey
  yapmaz (hep girişli, ad dolu).
- `SupabaseUserRepository`: kendi `users` satırını okur, yalnızca `ad`'ı
  günceller. Supabase modunda profilde telefon formda salt okunur ("Numarayı
  değiştir" ayrı akış, 8b), e-posta yok/gizli; "Hesabımı sil" gerçek (8b);
  "Çıkış yap" gerçekten çıkış yapar (mock modda yalnızca SnackBar).
- GEÇİCİ DURUM (Aşama 6b sonrası): Supabase modunda giriş, profil
  (`users.ad`), paket (yakındaki, arama, detay), işletme (müşteri tarafı
  `getBusinessById`) okuması, favoriler ve müşteri sipariş akışı (rezervasyon,
  iptal, Siparişlerim, onay ekranı, puan) gerçek; ödeme (mock) ve işletme
  modu hâlâ MOCK/bağlanmamış. Sonuçları:
  - Rezervasyon Supabase modunda ÇALIŞIR (5a'daki "Sipariş verme yakında"
    engeli ve `OrderingUnavailableException` kaldırıldı). Ödeme hâlâ
    `MockPaymentService`; mock ödeme id'si `create_order`'a `p_odeme_id` olur.
  - İşletme modu: Aşama 7b-1'de panel bağlandı (bkz. "Aşama 7b-1"); başvuru
    ve teslim doğrulama 7b-2'de bağlandı (bkz. "Aşama 7b-2").
  - Mock verideki `user-1` ve Moda Fırını sahipliği gerçek kullanıcıyla
    eşleşmez (`make_owner_dev.sql` yalnızca veritabanını etkiler).
  - Paket/işletme okuması gerçek Supabase'e karşı emülatörde doğrulandı
    (birim testleri ağsız: satır→model eşleyiciler, RPC parametreleri).
- Ön koşul (kodla çözülmez): Supabase Dashboard → Authentication → Phone'da SMS
  sağlayıcısı (Twilio vb.) açılmalı ya da geliştirmede test numarası/OTP
  tanımlanmalı; `config.toml`'da `[auth.sms] enabled = false`.

Aşama 8b (hesap silme ve telefon değiştirme, Supabase modu):
- Hesap silme: `SupabaseUserRepository.deleteAccount` →
  `client.functions.invoke('delete-account')` (supabase_flutter functions
  istemcisi; oturum token'ı otomatik gider). Başarıda `auth.signOut(scope:
  local)`: yerel oturum hemen kapanır, `authUserProvider` null olur, router
  giriş ekranına yönlendirir; oturuma bağlı provider'lar (profil, siparişler,
  favoriler) oturum değişince yeniden kurulur, işletme modu müşteriye döner.
  gotrue yerel çıkıştan sonra sunucuya da çıkış atar; kullanıcı silinmiş
  olduğundan 401/403/404 yok sayılır, başka hata `deleteAccount`'ta yutulur.
- Hata eşleme saf: `profile/data/account_deletion_mapper.dart`
  (`accountDeletionExceptionFromFunction(FunctionException)`; `details`
  harita ya da JSON metni): GC002 → `AccountDeletionException(activeOrders,
  count: detail.aktif_siparis)` ("Teslim bekleyen N siparişin var. ... teslim
  al ya da iptal et."), GC003 → `ownsBusiness` (`detail.isletme_sayisi`;
  "Tek sahibi olduğun N işletme var. ... destek ekibiyle iletişime geç.");
  GC001, `silme_basarisiz`, `yapilandirma`, bilinmeyen gövde, ağ hatası →
  `failed` ("Hesabın silinemedi. Tekrar dene."). `detail` eksik/bozuksa sayı 0
  ve mesaj sayısız söylenir. Onay diyaloğu (`showDeleteAccountDialog`) aynı;
  ekran istisnanın mesajını SnackBar'da gösterir, oturum açık kalır.
- Telefon değiştirme (`/profil/telefon` → `/profil/telefon/kod`, Kişisel
  bilgiler'deki "Numarayı değiştir"): `AuthRepository.requestPhoneChange`
  (`auth.updateUser(UserAttributes(phone))`; yeniden gönderme de aynı çağrı) ve
  `verifyPhoneChange` (`verifyOTP(type: OtpType.phoneChange)`). Numara kod
  doğrulanana kadar değişmez. Giriş akışının görünümleri paylaşılır:
  `auth/presentation/widgets/phone_entry_view.dart` (`PhoneEntryView`) ve
  `code_entry_view.dart` (`CodeEntryView`, 60 sn yeniden gönderme dahil);
  `PhoneScreen`/`CodeScreen` ve `PhoneChangeScreen`/`PhoneChangeCodeScreen`
  yalnızca ne çağrılacağını verir.
- Hatalar (`mapAuthError` → `AuthFailure`): `phone_exists` → `phoneInUse`
  ("Bu numara başka bir hesapta kayıtlı."), aynı numara istemcide
  `samePhone` (SMS gönderilmez), `otp_expired` → `expiredCode` (yanlış ve
  süresi geçmiş kod aynı), 429/rate limit → `tooManyRequests`, ağ → `network`.
- Başarıdan sonra `context.go(profilePersonalInfo)` ile Kişisel bilgiler'e
  dönülür, ardından `CurrentUser.reload()` profili yeniden okur
  (`users.telefon`'u sunucu trigger'ı günceller; `authUserProvider` kimliği
  değişmediği için profil kendiliğinden yenilenmez). DİKKAT: imperatif
  `pop` + profil okuması (router yenilemesi) birlikte ekran yığınını eski
  konuma geri döndürüyordu; bu yüzden `go` kullanılır, `pop` değil.
- İşletme paneli teslim bekleyenler satırı: kod yoksa (Supabase'de işletmeye
  kod gelmez) "kod sonu" hiç gösterilmez ("2 paket"); kod varsa "1 paket ·
  kod sonu 207".
- Mock mod değişmedi. Testler ağsız: `account_deletion_test.dart` (eşleme,
  `FakeSupabase` ile Edge Function isteği ve çıkış, ekran), `phone_change_test.dart`
  (istek biçimi, hata eşleme, akış), `pending_pickups_section_test.dart`;
  ortak sahte istemci `test/features/auth/supabase_test_client.dart`.
  `FakeAuthRepository` telefon değiştirme çağrılarını kaydeder.

Android derleme notu: `compileSdk` 37 kullanılıyor; `android/gradle.properties`
içinde `-Xmx4G` (Gradle JVM belleği) ayarlı. Bu ikisini düşürme.

Dev örnek verisi (`supabase/dev/`, migration DEĞİL, prod'da çalıştırılmaz):
- `seed_dev.sql`: SQL Editor'e yapıştırılıp çalıştırılır. Mock'taki 9 işletmeyi
  (sabit uuid: `biz-N` → `00000000-0000-4000-8000-00000000000N`) ve bugünün
  (Europe/Istanbul) paketlerini yazar; auth/users/orders/reviews oluşturmaz.
  Paketler günlük eskir: her gün (veya paketler bayatlayınca) yeniden çalıştır;
  siparişsiz eski paketleri silip bugünküleri kurar, siparişli pakete dokunmaz.
- `make_owner_dev.sql`: başındaki telefonu düzenle; o telefonla giriş yapmış
  (Aşama 4) `public.users` kullanıcısını Moda Fırını'nın `sahip` üyesi yapar.
  Önce `seed_dev.sql` çalışmış olmalı.

Test kuralları:
- Çalışırken yalnızca değiştirdiğin özelliğin test dosyalarını çalıştır
  (`timeout 300 flutter test test/<dosya>_test.dart`). Tüm test paketini
  yalnızca işin en sonunda bir kez çalıştır. Test çıktısında yalnızca
  başarısız olan testleri incele.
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
- Mock'lar mümkünse eşzamanlı okunur (`currentBag`, `currentBusiness`,
  `ordersOfBusiness`); `tester.runAsync` gerektiğinde kullanılabilir (font
  artık gömülü, ağ isteği yok).
- Zamana bağlı testlerde `clockProvider` değişken bir saatle ezilir;
  `minuteClockProvider` `pump(const Duration(minutes: 1))` ile ilerler.
- (11.11.2026) "Testler birlikte donuyor" sorunu yeniden üretilemedi;
  kod tarafında neden bulunmadı, en olası neden o sıradaki dolu disktir
  (test derleme çıktıları yazılamıyordu).

Bilinen eksikler:
- Mock modda tüm veri mock; Supabase modu tamamlandı (sipariş kontrolleri
  ve `kalan_adet` güncellemesi `create_order` RPC'sinde atomik). Gerçek
  ödemede akış sunucuya taşınacak (paket ayır → iyzico/PayTR → webhook ile
  kesinleştir); şimdilik istemci "öde → sipariş oluştur → hata olursa iade"
  sırasını izliyor.
- Supabase'de eksik: iade akışı
  (`iade_edildi`'yi yazan yok), işletme iptali (`iptal_isletme`) RPC'si,
  onaylı işletmeyi askıya alma/kapatma/devretme, çalışan (`calisan`)
  ekleme/çıkarma RPC'si. Bu yüzden onaylı işletmenin tek sahibi hesabını
  silemez (GC003); şimdilik admin işi.
  Aşama 8a (gelmedi işi, temizlik, auth → users senkronu, hesap silme
  kontrolleri, `delete-account` Edge Function) yazıldı, push/deploy
  edildi: migration push edildi, `account_jobs_check.sql` geçti,
  `delete-account` deploy edildi, cron işleri (`gelmedi-isaretle`,
  `gunluk-temizlik`) aktif; hesap silme emülatörde çalışıyor.
  `create_order`/`cancel_order`/`my_orders` yazıldı (6a) ve istemci
  `SupabaseOrderRepository` ile bağlandı (6b). İşletme RPC'leri yazıldı
  (7a: başvuru, onay/ret, `my_businesses`, `business_orders`,
  `business_earnings`, `business_follower_count`, `add_bag_quantity`,
  `verify_pickup`, paket kuralları trigger'ı) push edildi ve
  `business_rpcs_check.sql` geçti; Dart'a panel tarafı 7b-1'de bağlandı,
  `apply` ve `verify_pickup` 7b-2'de bağlandı. Okuma RPC'lerini
  paket/işletme okuması kullanıyor (Aşama 5a), favoriler tabloyu doğrudan
  kullanıyor (5b).
- Mock `verifyPickup` sunucudan hâlâ bir noktada ayrılır: elle girilen kodu
  tüm işletmelerde arar (başka işletmenin siparişi `PickupWrongBusinessException`;
  sunucu elle kodla başka işletmeyi aramaz, `kod_bulunamadi` + deneme sayar).
  Deneme sınırı/kilit artık mock'ta da sunucuyla aynı.
- Sipariş RPC'leri: `my_orders.normal_tutar` paketin güncel normal
  fiyatından hesaplanır (sipariş anı kopyası değil); teslim saatleri de
  paketten okunur (satış sonrası değişiklik kısıtlanmıyor). Eşzamanlılık
  (advisory kilit, FOR UPDATE) kontrol betiğinde sınanamaz, iki bağlantıyla
  elle denenmeli. İptal sınırı sunucuda `≤ başlangıç − 2 saat`, mock'ta
  `<` (tek anlık fark). `my_orders` sayfalama yapmaz.
- İşletme tarafı:
  - Admin paneli yok; başvurular mock'ta 1 sn sonra otomatik onaylanır.
    Supabase'de onay/ret SQL Editor'den (`supabase/admin/isletme_onay.sql`);
    ret gerekçesi saklanmıyor, başvurana bildirim yok.
  - Teslim doğrulama mock'ta istemcide (üyelik kontrolü yok); Supabase
    `verify_pickup` yazıldı (7a), istemci 7b-2'de bağlandı (emülatörde
    gerçek veritabanına karşı çalışıyor). Gelmedi mock'ta yalnızca okumada
    hesaplanıyor; Supabase'de 15 dk'lık iş tabloya yazar (8a). İşletme iptali
    (`iptal_isletme`) arayüzü ve RPC'si yok.
  - `verify_pickup` / paket kuralları: eşzamanlılık (advisory kilit, FOR
    UPDATE) kontrol betiğinde sınanamaz. `business_rpcs_check.sql` gece
    yarısından sonraki ilk 2 dakikada çalıştırılmamalı. Paket trigger'ı
    istemciyi `current_user = authenticated` ile ayırt eder; service role
    ile yazan bir Edge Function kurallardan muaf olur.
  - Uygulama modu ve işletme seçimi bellekte; birden fazla onaylı işletmede
    ilki seçilir (işletme seçici yok). Mod değiştirirken üyelik yeniden
    doğrulanmıyor (Supabase'de RLS korur). `calisan` rolünde yalnızca kazanç
    kartı ve komisyon/ücretsiz dönem etiketi gizlenir; çalışan ekleme/çıkarma
    arayüzü yok. Paket silme arayüzü/yöntemi yok (RLS silmeye izin verir).
  - İşletme modu günde 1 paket varsayar; örnek veride Moda Fırını'nın 2
    paketi olduğundan panel yalnızca en erken teslimli olanı (`bag-1`)
    gösterir. Paket başlığı kategoriden türetiliyor (`bags.baslik` formda
    sorulmuyor). Satış başladıktan sonra fiyat/saat kilitlidir (sunucu GB011,
    mock ve form aynı kuralı uygular).
  - Kazanç mock'ta istemcide hesaplanıyor (`computeEarnings`, gelmediyi
    sayar; sunucuyla aynı kural); Supabase'de `business_earnings`. Nihai kaynak ödeme sağlayıcısının hakedişi
    olmalı (2. aşama). IBAN'ın bankada gerçekten var olduğu ve
    yetkili adına olduğu doğrulanmıyor (biçim + mod-97); vergi no için
    yalnızca hane sayısı (VKN/TCKN sağlama algoritması yok).
  - Takipçi sayısı mock'ta sabit (`biz-1`: 23); push bildirimi 2. aşamada.
- Siparişler mock modda yalnızca bellekte; uygulama kapanınca silinir
  (Supabase modunda kalıcı).
- Mock modda gerçek giriş yok: tek mock kullanıcı. Mock'ta "Çıkış yap"
  yalnızca SnackBar gösterir; hesap silme yalnızca mock kullanıcıyı siler.
  Supabase modunda giriş, hesap silme ve telefon değiştirme
  arayüzde gerçek (8b); e-posta değiştirme YOK (telefonla giriş; e-posta alanı
  salt okunur, boşsa gizli). Giriş, hesap silme ve telefon değiştirme
  emülatörde gerçek sunucuya karşı denendi, çalışıyor (fiziksel cihazda
  denenmedi). Supabase yanlış ve süresi geçmiş SMS kodu için aynı
  hatayı (`otp_expired`) döndürür; ekranda tek mesajla anlatılır.
- Konum tercihi cihazda kalıcı (`profile/data/location_preference_store.dart`,
  `shared_preferences`, anahtar `location_preference`; her iki modda aynı).
  Yalnızca tür + semt kimliği (`current` | `district:<id>`) saklanır; koordinat
  ya da cihaz konumu ASLA (KVKK). Bozuk/bilinmeyen değer sessizce "Mevcut
  konumum"a döner. Oturum kapanınca (`authUserProvider` dolu → null: çıkış,
  hesap silme) ve `CurrentUser.deleteAccount`'ta (mock dahil) silinir.
  `main` her zaman `SharedPreferences` yükler (`locationPreferenceStoreProvider`
  ezilir; yüklenemezse/testlerde yalnızca bellekte). Testler:
  `test/features/profile/location_preference_persistence_test.dart`.
- Profil bilgileri yalnızca bellekte (mock modda).
  Bildirim tercihleri Supabase modunda sunucuya bağlı (B3b); mock modda yalnızca bellekte.
- Mock modda "Kart ekle" işlevsiz ("Yakında"); ödeme özetindeki "Değiştir" kaldırıldı
  (bkz. "İşlevsiz butonlar"). KVKK ve
  kullanım koşulları metni taslak; yayın öncesi hukuki metin gerekli.
  KVKK aydınlatma metnine Crashlytics (Google/Firebase'e çökme verisi,
  cihaz bilgisi ve Supabase kullanıcı uuid'inin aktarımı) da eklenmeli.
  KVKK ve kullanım koşulları metinlerinde destek adresi
  (`SupportConstants.email`) veri sorumlusu iletişimi olarak da yer almalı;
  marka belli olunca alan adlı adrese geçilecek (sabit tek satırla değişir,
  metinler de güncellenmeli).
- Arama: mock modda istemcide süzülür (`searchBags` saf fonksiyonu,
  `nearbyBagsProvider` üstünde); Supabase modunda `search_bags` RPC'siyle
  sunucuda süzülür (`searchPreviewProvider` → `_serverSearchProvider`; filtre
  panelindeki canlı sayı her taslak değişiminde ağ isteği atar; dakika saatini
  izlemez, bu yüzden rezervasyonu kapanan paket bir sonraki sorguya kadar
  listede kalabilir). Mesafe "sınırsız" = 10 km. Arama/filtre durumu yalnızca bellekte.
- Puan mock modda yalnızca bellekte (`Order.rating`); Supabase modunda
  `reviews` insert'i (6b). Yazılı yorum 2. aşamada.
- Favoriler Supabase modunda kalıcı (`favorites`), mock modda yalnızca
  bellekte. Supabase'deki favori okuma/yazma emülatörde gerçek
  veritabanına karşı çalışıyor (birim testleri ağsız). "Paket çıkınca bildirim" anahtarı yalnızca
  tercihi kaydeder; push bildirimi 2. aşamada.
- Giriş ekranlarının (`features/auth/presentation`: telefon, kod, ad) tasarımı
  GEÇİCİDİR, ileride yenilenecek. Mantık repository/provider katmanında
  olduğundan yalnızca ekranlar değiştirilir.
- Harita yalnızca Ara sekmesinde (ve işletme başvurusundaki konum seçicide);
  Keşfet'te harita yok. Karolar Stadia Maps'ten (bkz. "Harita (Stadia)");
  ücretsiz plan ticari kullanıma uygun değil, pilotta Starter plana geçilmeli.
  Semt listesi sabit (5 Kadıköy semti); adres arama/ters geocoding yok
  ("Mevcut konumum" seçiliyken ad olarak "Mevcut konumun" yazar). Sipariş
  onayında mesafe gösterilmiyor (yalnızca "Adres").
- İşlevsiz butonlar (temizlendi, 14.11.2026). KALDIRILDI, ileride geri
  eklenecek:
  - Keşfet başlığındaki zil: bildirim geçmişi (gelen kutusu) yazılınca geri
    gelir (`notification_outbox` istemciye kapalı; okuma RPC'si + ekran gerekir).
  - Paket detayındaki paylaş ikonu: uygulama mağaza bağlantısı/derin bağlantı
    hazır olunca (`BagHeroHeader`'a `onShare` geri eklenir).
  - Ödeme özetindeki kart satırında "Değiştir": gerçek ödeme (iyzico/PayTR
    saklı kart) gelince; şimdilik `PaymentMethodTile` yalnızca bilgi.
  Supabase modunda Profil'de "Ödeme yöntemleri" satırı GİZLİ ve
  `/profil/odeme` rotası Profil'e yönlendirir (mock modda aynen; "Kart ekle"
  "Yakında"); gerçek ödemeyle birlikte açılacak.
  "Tümünü gör" (Keşfet) artık gerçek: Ara'yı liste modunda açar
  (`searchViewModeProvider`, `searchBrowseAllProvider`); Keşfet'te seçili
  kategori varsa Ara'nın kategori süzgeci o kategoriyle gelir, yoksa kategori
  süzgeci temizlenir ve tüm paketler listelenir (diğer filtreler korunur).
  Mock'a özgü kalanlar: çıkış SnackBar'ı, kampanya anahtarı.
- Modeller düz sınıf; freezed/json_serializable henüz kullanılmıyor.
- Metinler kod içinde; ARB dosyalarına taşınmadı.
- Görünüm (Profil ve işletme ekranları dahil), yol tarifi, QR
  okunabilirliği, kamera ile QR okutma, fener, kamera izni ve "Ayarları
  aç", titreşim (iOS'ta `permission_handler` Podfile makroları
  ayarlanmadı; yalnızca `openAppSettings` kullanılıyor), konum izni, harita karoları ve konum seçme iğnesi gerçek
  cihazda doğrulanmadı.

Supabase geçişi TAMAMLANDI: şema ✓, RLS ✓, okuma RPC'leri ✓, auth (telefon
OTP) ✓, paket/işletme okuma ✓ (5a), favoriler ✓ (5b), müşteri sipariş akışı ✓
(6a/6b), işletme RPC'leri ve paneli ✓ (7a/7b-1/7b-2), gelmedi işi + temizlik +
auth senkronu + hesap silme ✓ (8a), hesap silme ve telefon değiştirme
arayüzü ✓ (8b). Tüm migration'lar push edildi; `rls_check`, `read_rpcs_check`,
`order_rpcs_check`, `business_rpcs_check`, `account_jobs_check` 0 KALDI ile
geçti; `delete-account` deploy edildi; cron işleri aktif. Emülatörde
Supabase modunda uçtan uca denendi: giriş, Keşfet/Ara/detay, favoriler,
sipariş/iptal, işletme paneli, adet ekleme, elle kodla teslim, kazanç, puan,
telefon değiştirme, hesap silme.

Sıradaki işler (Supabase dışı / sonraki aşamalar): gerçek ödeme (Aşama 2:
iyzico/PayTR, `create_order` EXECUTE'unun Edge Function/webhook'a taşınması),
iade akışı, işletme iptali, çalışan ekleme/çıkarma, admin paneli, push
bildirimleri (B2a veritabanı ve B2b postacı push/deploy edildi;
B3a/B3b Dart yazıldı ve B4'te emülatörde denendi; fiziksel cihaz ve iOS denenmedi), ARB/freezed, e-posta değiştirme (gerekirse). Fiziksel cihazda
kamera ile QR, konum ve SMS denemeleri hâlâ yapılmadı.

## Kod tarzı
- `flutter analyze` uyarısız olmalı; `dart format` uygulanmış olmalı.
- Widget'lar küçük ve tek sorumluluklu; iş mantığı provider/repository'de.
- Yeni özellik eklerken ilgili repository için test yaz.
- Satır sonları `.gitattributes` ile LF'ye sabit (çalışma ağacında da; yalnızca
  `*.bat/*.cmd/*.ps1` CRLF). `core.autocrlf` ayarına gerek yok; Windows'ta
  `flutter run` sonrası üretilen dosyalar artık "modified" görünmez. Yeni ikili
  uzantı eklenirse `.gitattributes`'a `binary` olarak yazılır.
