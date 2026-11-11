-- =====================================================================
-- fix_read_rpcs_types: nearby_bags RETURN QUERY tip uyuşmazlığı
--
-- Hata: "structure of query does not match function result type —
-- Returned type numeric does not match expected type numeric(3,2) in
-- column 19" (puan).
--
-- Neden: Postgres fonksiyon dönüşlerinde typmod'u (numeric(3,2)'deki
-- (3,2)) atar. business_rating `returns table (puan numeric(3, 2), ...)`
-- yazsa da sonuç düz `numeric`'tir; görünümlerdeki `puan` da düz
-- numeric'tir. plpgsql RETURN QUERY ise sütun tiplerini typmod dahil
-- birebir ister ve bag_listing.puan numeric(3,2)'dir.
--
-- Sütun sütun karşılaştırma (bag_listing ↔ bag_listings görünümü):
--   1-16  id … kategori : tablo sütunları; tip ve typmod (numeric(10,2)
--                         fiyatlar dahil) korunuyor — uyumlu
--   17-18 lat, lng      : st_y/st_x → double precision — uyumlu
--   19    puan          : numeric ≠ numeric(3,2) — HATA
--   20    degerlendirme_sayisi : integer — uyumlu
--   21    mesafe_m      : st_distance(geography) → double precision — uyumlu
-- Yine de görünümdeki ya da PostGIS'teki ileride değişecek bir tip
-- sessizce kırmasın diye HER sütun tipteki karşılığına açıkça cast edilir.
--
-- Diğerleri:
--   * search_bags: `select n.* from nearby_bags(...)` — satırlar zaten
--     bag_listing tipinde; risk yok, değişmedi.
--   * business_rating (language sql): SQL fonksiyonları dönüşü
--     typmod'suz karşılaştırır; gövde zaten ::numeric(3,2) ile cast
--     ediyor. Değişmedi.
--   * Görünümler: kendi sütun tiplerini sorgudan alır, dönüş tipi
--     beklemez; değişmedi (puan görünümde düz numeric, değer 2 hanedir).
--
-- İmza, davranış ve yetkiler aynı. `create or replace` sahipliği ve
-- yetkileri korur; yetkiler yine de açıkça yeniden yazıldı.
-- =====================================================================

create or replace function public.nearby_bags(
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

  -- Her sütun public.bag_listing'deki tipine açıkça cast edilir
  -- (RETURN QUERY typmod dahil birebir eşleşme ister).
  return query
  select v.id::uuid,
         v.business_id::uuid,
         v.baslik::text,
         v.aciklama::text,
         v.normal_fiyat::numeric(10, 2),
         v.satis_fiyati::numeric(10, 2),
         v.adet::integer,
         v.kalan_adet::integer,
         v.teslim_baslangic::timestamptz,
         v.teslim_bitis::timestamptz,
         v.tarih::date,
         v.etiketler::text[],
         v.olusturma_zamani::timestamptz,
         v.isletme_ad::text,
         v.isletme_adres::text,
         v.kategori::public.isletme_kategorisi,
         v.lat::double precision,
         v.lng::double precision,
         v.puan::numeric(3, 2),
         v.degerlendirme_sayisi::integer,
         extensions.st_distance(v.konum, v_nokta)::double precision as mesafe_m
  from public.bag_listings v
  where v.bugun
    and extensions.st_dwithin(v.konum, v_nokta, p_yaricap_m)
  order by mesafe_m, v.id;
end;
$$;

revoke execute on function public.nearby_bags(double precision, double precision, double precision)
  from public, anon, authenticated;
grant  execute on function public.nearby_bags(double precision, double precision, double precision)
  to anon, authenticated;
