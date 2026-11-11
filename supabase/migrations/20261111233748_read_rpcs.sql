-- =====================================================================
-- read_rpcs: istemcinin OKUMA ihtiyaçları için RPC'ler ve görünümler
-- (Aşama 3b). Yazma RPC'leri (create_order, cancel_order,
-- verify_pickup, başvuru) sonraki adımlarda.
--
-- İçerik:
--   business_rating(id)  : security definer; YALNIZCA toplu puan
--                          (ortalama, sayı), yalnızca onaylı işletme.
--   business_listings    : onaylı işletmeler + lat/lng + puan (görünüm).
--   bag_listings         : onaylı işletmelerin paketleri + işletmenin
--                          herkese açık alanları + puan + `bugun`.
--   bag_listing (tip)    : nearby_bags / search_bags dönüş şekli.
--   nearby_bags          : bugünün paketleri, yarıçap içinde, mesafeye göre.
--   search_bags          : nearby_bags + Ara filtreleri (SearchFilters).
--
-- İlkeler:
--   * Görünümler `security_invoker`: çağıranın RLS'i ve sütun yetkileri
--     geçerli. Yalnızca anon'a açık sütunları okurlar; gizli sütunlar
--     (commission_rate, free_until, onay_zamani, business_private,
--     orders.odeme_id ...) hiçbir çıktıda yok.
--   * Onay süzgeci (`durum = 'onaylandi'`) görünümde AÇIKÇA yazılır:
--     üye politikası sahibine beklemedeki işletmesini de gösterir; müşteri
--     ekranlarına o işletme girmemeli.
--   * Ortak temel fonksiyon değil görünüm: `set search_path = ''` olan
--     fonksiyonlar planlayıcıda açılmaz (inline edilmez), görünümler
--     açılır; süzgeçler (id, business_id, tarih, mesafe) tablolara iner.
--   * Puan `reviews`'tan gelir ve anon `reviews`'ı okuyamaz; bu yüzden
--     tek security definer parça `business_rating`'dir ve yalnızca
--     ortalama + sayı döndürür (ekranda herkese zaten gösterilen değer).
--     Alternatif (businesses'a sayaç sütunu + trigger) da definer trigger
--     ister, şemayı büyütür ve cascade silmede senkron tutulmalıdır.
--   * "Bugün" ve saat karşılaştırmaları sunucuda: `bags.tarih`
--     (teslim_baslangic'ın Europe/Istanbul günü) ile bugünün
--     Europe/Istanbul günü; `now()` timestamptz olduğundan saat
--     karşılaştırmaları saat diliminden bağımsızdır.
--   * EXECUTE public'ten ve Supabase'in varsayılan yetkilerinden geri
--     alınır, yalnızca anon ve authenticated'a açıkça verilir.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Puan: yalnızca toplu sonuç döndüren en dar security definer.
--    Gruplamasız toplama her zaman tek satır döner; onaylı olmayan ya da
--    olmayan işletme için (0, 0). Kişi/sipariş/yorum verisi döndürmez.
-- ---------------------------------------------------------------------
create function public.business_rating(p_business_id uuid)
returns table (puan numeric(3, 2), degerlendirme_sayisi integer)
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(round(avg(r.puan), 2), 0)::numeric(3, 2),
         count(r.id)::integer
  from public.businesses b
  join public.bags bg   on bg.business_id = b.id
  join public.orders o  on o.bag_id = bg.id
  join public.reviews r on r.order_id = o.id
  where b.id = p_business_id
    and b.durum = 'onaylandi';
$$;

comment on function public.business_rating(uuid) is
  'Onaylı işletmenin puan ortalaması (2 hane, puan yoksa 0) ve değerlendirme sayısı. '
  'Security definer: anon reviews okuyamaz; yalnızca toplu sonuç döner.';

-- Görünümler invoker olduğu için çağıranın EXECUTE yetkisi gerekir.
-- private şemasına konamaz (anon'un orada usage'ı bilerek yok).
revoke execute on function public.business_rating(uuid) from public, anon, authenticated;
grant  execute on function public.business_rating(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. business_listings: onaylı işletmelerin herkese açık alanları.
--    Müşteri tarafı tek işletme (getBusinessById) ve Favoriler kartı.
-- ---------------------------------------------------------------------
create view public.business_listings
with (security_invoker = true)
as
select b.id,
       b.ad,
       b.adres,
       b.kategori,
       b.konum,
       extensions.st_y(b.konum::extensions.geometry) as lat,
       extensions.st_x(b.konum::extensions.geometry) as lng,
       p.puan,
       p.degerlendirme_sayisi,
       b.olusturma_zamani
from public.businesses b
cross join lateral public.business_rating(b.id) p
where b.durum = 'onaylandi';

comment on view public.business_listings is
  'Onaylı işletmeler: herkese açık alanlar, lat/lng ve puan. security_invoker.';

-- ---------------------------------------------------------------------
-- 3. bag_listings: onaylı işletmelerin paketleri (gün kısıtı yok).
--    Paket detayı (`id = ...`) ve favori işletmelerin bugünkü paketleri
--    (`business_id in (...) and bugun`) buradan okunur.
-- ---------------------------------------------------------------------
create view public.bag_listings
with (security_invoker = true)
as
select bg.id,
       bg.business_id,
       bg.baslik,
       bg.aciklama,
       bg.normal_fiyat,
       bg.satis_fiyati,
       bg.adet,
       bg.kalan_adet,
       bg.teslim_baslangic,
       bg.teslim_bitis,
       bg.tarih,
       bg.etiketler,
       bg.olusturma_zamani,
       bl.ad      as isletme_ad,
       bl.adres   as isletme_adres,
       bl.kategori,
       bl.lat,
       bl.lng,
       bl.puan,
       bl.degerlendirme_sayisi,
       bl.konum,
       -- Paketin günü (Europe/Istanbul) bugün mü.
       bg.tarih = (now() at time zone 'Europe/Istanbul')::date as bugun
from public.bags bg
join public.business_listings bl on bl.id = bg.business_id;

comment on view public.bag_listings is
  'Onaylı işletmelerin paketleri + işletmenin herkese açık alanları ve puanı; '
  'bugun = paketin Europe/Istanbul günü bugün. security_invoker.';

revoke all on public.business_listings from anon, authenticated;
revoke all on public.bag_listings      from anon, authenticated;
grant select on public.business_listings to anon, authenticated;
grant select on public.bag_listings      to anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. RPC dönüş şekli (nearby_bags ve search_bags ortak).
--    bag_listings'in sütunları (konum ve bugun hariç) + mesafe_m.
-- ---------------------------------------------------------------------
create type public.bag_listing as (
  id                   uuid,
  business_id          uuid,
  baslik               text,
  aciklama             text,
  normal_fiyat         numeric(10, 2),
  satis_fiyati         numeric(10, 2),
  adet                 integer,
  kalan_adet           integer,
  teslim_baslangic     timestamptz,
  teslim_bitis         timestamptz,
  tarih                date,
  etiketler            text[],
  olusturma_zamani     timestamptz,
  isletme_ad           text,
  isletme_adres        text,
  kategori             public.isletme_kategorisi,
  lat                  double precision,
  lng                  double precision,
  puan                 numeric(3, 2),
  degerlendirme_sayisi integer,
  -- Verilen konumdan işletmeye metre (küre üzerinde).
  mesafe_m             double precision
);

-- ---------------------------------------------------------------------
-- 5. nearby_bags: bugünün (Europe/Istanbul) paketleri, yarıçap içinde,
--    yakından uzağa. Tükenen ve rezervasyonu kapanan paketler DAHİL
--    (Keşfet kart durumunu istemci gösterir). Yarıçap üst sınırı 50 km.
--
--    Not: anon/authenticated için businesses'ta RLS olduğundan, sızdırmaz
--    (leakproof) olmayan PostGIS operatörleri indeks koşulu olarak
--    kullanılmayabilir; planlayıcı o zaman bags(tarih) indeksinden
--    başlayıp mesafeyi süzgeç olarak uygular. Veri büyüyünce EXPLAIN
--    ile bakılmalı.
-- ---------------------------------------------------------------------
create function public.nearby_bags(
  p_lat      double precision,
  p_lng      double precision,
  p_yaricap_m double precision default 10000
)
returns setof public.bag_listing
language plpgsql
stable
set search_path = ''
as $$
declare
  v_nokta extensions.geography;
begin
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90
     or p_lng not between -180 and 180 then
    raise exception using
      errcode = '22023',
      message = format('Geçersiz konum: %s, %s.', p_lat, p_lng);
  end if;

  if p_yaricap_m is null or p_yaricap_m <= 0 or p_yaricap_m > 50000 then
    raise exception using
      errcode = '22023',
      message = format('Yarıçap 0 ile 50000 m arasında olmalı (gelen: %s).', p_yaricap_m);
  end if;

  v_nokta := extensions.st_setsrid(
    extensions.st_makepoint(p_lng, p_lat), 4326
  )::extensions.geography;

  return query
  select v.id,
         v.business_id,
         v.baslik,
         v.aciklama,
         v.normal_fiyat,
         v.satis_fiyati,
         v.adet,
         v.kalan_adet,
         v.teslim_baslangic,
         v.teslim_bitis,
         v.tarih,
         v.etiketler,
         v.olusturma_zamani,
         v.isletme_ad,
         v.isletme_adres,
         v.kategori,
         v.lat,
         v.lng,
         v.puan,
         v.degerlendirme_sayisi,
         extensions.st_distance(v.konum, v_nokta) as mesafe_m
  from public.bag_listings v
  where v.bugun
    and extensions.st_dwithin(v.konum, v_nokta, p_yaricap_m)
  order by mesafe_m, v.id;
end;
$$;

comment on function public.nearby_bags(double precision, double precision, double precision) is
  'Bugünün (Europe/Istanbul) onaylı işletme paketleri, yarıçap (m, en fazla 50000) içinde, '
  'mesafeye göre. Tükenen/kapanan paketler dahil.';

revoke execute on function public.nearby_bags(double precision, double precision, double precision)
  from public, anon, authenticated;
grant  execute on function public.nearby_bags(double precision, double precision, double precision)
  to anon, authenticated;

-- ---------------------------------------------------------------------
-- 6. search_bags: Ara sekmesi (SearchFilters / searchBags karşılığı).
--    nearby_bags üzerine kurulur (doğrulama, gün, yarıçap ve dönüş şekli
--    ortak). Yalnızca rezerve edilebilenler: kalan_adet > 0 ve
--    rezervasyon teslim bitişinden 30 dk öncesine kadar.
--
--    p_yaricap_m        : maxDistanceKm * 1000 ("sınırsız" = 10000)
--    p_metin            : kelimelere bölünür (ilk 100 karakter); HER
--                         kelime işletme adı, açıklama ya da kategori
--                         adında geçmeli. Türkçe harf katlama
--                         (I→ı, İ→i; TurkishText.fold ile aynı).
--    p_kategoriler      : null/boş = hepsi
--    p_max_fiyat        : satis_fiyati <= (dahil)
--    p_simdi_alinabilir : teslim_baslangic <= now() < teslim_bitis
--    p_etiketler        : pakette hepsi olmalı
--    p_siralama         : mesafe | fiyat | teslim_saati; eşitlikte mesafe
-- ---------------------------------------------------------------------
create function public.search_bags(
  p_lat              double precision,
  p_lng              double precision,
  p_yaricap_m        double precision default 10000,
  p_metin            text default null,
  p_kategoriler      public.isletme_kategorisi[] default null,
  p_max_fiyat        numeric default null,
  p_simdi_alinabilir boolean default false,
  p_etiketler        text[] default null,
  p_siralama         text default 'mesafe'
)
returns setof public.bag_listing
language plpgsql
stable
set search_path = ''
as $$
declare
  v_kelimeler text[];
begin
  if p_siralama is null or p_siralama not in ('mesafe', 'fiyat', 'teslim_saati') then
    raise exception using
      errcode = '22023',
      message = format('Geçersiz sıralama: %s (mesafe | fiyat | teslim_saati).', p_siralama);
  end if;

  v_kelimeler := array(
    select lower(translate(k, 'IİŞĞÜÖÇ', 'ıişğüöç'))
    from regexp_split_to_table(left(coalesce(p_metin, ''), 100), '\s+') as k
    where k <> ''
  );

  return query
  select n.*
  from public.nearby_bags(p_lat, p_lng, p_yaricap_m) n
  cross join lateral (
    -- Satır ayracı: kelimede boşluk olmadığından alanlar arası eşleşme olmaz.
    select lower(translate(
             n.isletme_ad || E'\n' || n.aciklama || E'\n' ||
             case n.kategori
               when 'firin'    then 'Fırın'
               when 'pastane'  then 'Pastane'
               when 'restoran' then 'Restoran'
               when 'market'   then 'Market'
               when 'kafe'     then 'Kafe'
             end,
             'IİŞĞÜÖÇ', 'ıişğüöç')) as metin
  ) h
  where n.kalan_adet > 0
    and now() < n.teslim_bitis - interval '30 minutes'
    and (cardinality(coalesce(p_kategoriler, '{}')) = 0
         or n.kategori = any (p_kategoriler))
    and (p_max_fiyat is null or n.satis_fiyati <= p_max_fiyat)
    and (not coalesce(p_simdi_alinabilir, false)
         or (n.teslim_baslangic <= now() and now() < n.teslim_bitis))
    and (p_etiketler is null or n.etiketler @> p_etiketler)
    and not exists (
      select 1
      from unnest(v_kelimeler) as w
      where strpos(h.metin, w) = 0
    )
  order by
    case when p_siralama = 'fiyat'        then n.satis_fiyati     end,
    case when p_siralama = 'teslim_saati' then n.teslim_baslangic end,
    n.mesafe_m,
    n.id;
end;
$$;

comment on function public.search_bags(
  double precision, double precision, double precision, text,
  public.isletme_kategorisi[], numeric, boolean, text[], text
) is
  'Ara: nearby_bags + metin/kategori/fiyat/şimdi alınabilir/etiket filtreleri ve sıralama; '
  'yalnızca rezerve edilebilen paketler.';

revoke execute on function public.search_bags(
  double precision, double precision, double precision, text,
  public.isletme_kategorisi[], numeric, boolean, text[], text
) from public, anon, authenticated;
grant execute on function public.search_bags(
  double precision, double precision, double precision, text,
  public.isletme_kategorisi[], numeric, boolean, text[], text
) to anon, authenticated;
