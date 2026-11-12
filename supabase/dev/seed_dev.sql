-- =====================================================================
-- seed_dev.sql: YALNIZCA DEV projesi için örnek veri.
--
-- Migration DEĞİL; prod'da ÇALIŞTIRMA. Supabase SQL Editor'e yapıştırılıp
-- (postgres rolüyle) çalıştırılır. Tekrar çalıştırılabilir:
--   * İşletmeler sabit uuid'lerle `on conflict do update` ile yazılır
--     (çoğalmaz).
--   * Paketler bugünün (Europe/Istanbul) tarihine göre kurulur. Önceki
--     çalıştırmalardan kalan, SİPARİŞİ OLMAYAN paketler silinip bugünküler
--     yeniden oluşturulur; siparişi olan pakete dokunulmaz (aynı paket bugün
--     zaten varsa tekrar eklenmez).
--   * auth.users / users / orders / reviews OLUŞTURULMAZ (puanlar 0 kalır).
--
-- Kaynak: MockBusinessRepository (mock_businesses.dart) ve
-- MockBagRepository. Mock id'leri ↔ sabit uuid:
--   biz-N → 00000000-0000-4000-8000-00000000000N
-- Paketler günlük eskir: her gün yeniden çalıştır.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- İşletmeler. Moda Fırını (biz-1) 12 gün önce onaylandı (komisyonsuz
-- dönem sürüyor); diğerleri 6 ay önce katıldı (dönem bitti, %15).
-- ---------------------------------------------------------------------
create temp table _seed_isletme (
  id       uuid,
  ad       text,
  adres    text,
  kategori public.isletme_kategorisi,
  lat      float8,
  lng      float8,
  yetkili  text
) on commit drop;

insert into _seed_isletme values
  ('00000000-0000-4000-8000-000000000001', 'Moda Fırını',            'Moda Caddesi, Kadıköy',                'firin',    40.98162,  29.02537,  'Deniz Kaya'),
  ('00000000-0000-4000-8000-000000000002', 'Bahariye Pastanesi',     'Bahariye Caddesi, Kadıköy',            'pastane',  40.987698, 29.033191, 'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000003', 'Caferağa Lokantası',     'Caferağa Mahallesi, Kadıköy',          'restoran', 40.992009, 29.021638, 'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000004', 'Yeldeğirmeni Şarküteri', 'Karakolhane Caddesi, Yeldeğirmeni',    'market',   40.996514, 29.02969,  'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000005', 'Kadife Sokak Kahvecisi', 'Kadife Sokak, Kadıköy',                'kafe',     40.990452, 29.03117,  'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000006', 'Altıyol Börekçisi',      'Altıyol, Kadıköy',                     'firin',    40.991995, 29.036267, 'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000007', 'Rıhtım Ocakbaşı',        'Rıhtım Caddesi, Kadıköy',              'restoran', 40.998521, 29.020479, 'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000008', 'Moda Manav & Market',    'Moda Caddesi, Kadıköy',                'market',   40.980572, 29.028034, 'İşletme Yetkilisi'),
  ('00000000-0000-4000-8000-000000000009', 'Kadıköy Simitçisi',      'Söğütlüçeşme Caddesi, Kadıköy',        'firin',    40.986717, 29.039906, 'İşletme Yetkilisi');

with src as (
  select
    s.*,
    case when s.id = '00000000-0000-4000-8000-000000000001'
         then now() - interval '12 days'
         else date_trunc('month', now()) - interval '6 months'
    end as onay
  from _seed_isletme s
)
insert into public.businesses
  (id, ad, adres, konum, kategori, durum, commission_rate,
   free_until, onay_zamani, olusturma_zamani)
select
  id, ad, adres,
  extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography,
  kategori, 'onaylandi', 0.15,
  onay + interval '1 month', onay, onay
from src
on conflict (id) do update set
  ad              = excluded.ad,
  adres           = excluded.adres,
  konum           = excluded.konum,
  kategori        = excluded.kategori,
  durum           = excluded.durum,
  commission_rate = excluded.commission_rate,
  free_until      = excluded.free_until,
  onay_zamani     = excluded.onay_zamani;

-- Sahte VKN / IBAN (yalnızca biçim kısıtlarına uyar).
insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
select id, yetkili, '1234567890', 'TR330006100519786457841326'
from _seed_isletme
on conflict (business_id) do update set
  yetkili_ad = excluded.yetkili_ad,
  vergi_no   = excluded.vergi_no,
  iban       = excluded.iban;

-- ---------------------------------------------------------------------
-- Paketler (bugün, Europe/Istanbul).
-- adet/kalan: mock'ta bag-1 5 adetten 3'ü kalmış; bag-8 tükenmiş (mock
-- toplamı 0 olduğundan adet=3 seçildi, kalan 0). Diğerlerinde satış yok.
-- olusturma_zamani: mock'taki "N dk önce" değeri.
-- ---------------------------------------------------------------------
create temp table _seed_paket (
  business_id uuid,
  kategori    text,
  aciklama    text,
  baslangic   time,
  bitis       time,
  normal      numeric(10, 2),
  satis       numeric(10, 2),
  adet        int,
  kalan       int,
  dk_once     int,
  etiketler   text[]
) on commit drop;

insert into _seed_paket values
  ('00000000-0000-4000-8000-000000000001', 'firin',    'Günün ekmek ve poğaçaları. Akşam elimizde ne kalırsa onu paketliyoruz.',                                                              '19:00', '20:00', 180, 60,  5, 3, 95,  '{vejetaryen}'),
  ('00000000-0000-4000-8000-000000000002', 'pastane',  'Vitrinde kalan pasta dilimleri ve kurabiyeler. Her gün taze üretiyoruz, ertesi güne bırakmıyoruz.',                                    '20:00', '21:00', 240, 80,  1, 1, 60,  '{vejetaryen}'),
  ('00000000-0000-4000-8000-000000000003', 'restoran', 'Günün tencere yemeklerinden kalanları karışık porsiyon olarak hazırlıyoruz. Genelde bir ana yemek, pilav ve bir yan yemek oluyor.',   '20:30', '21:30', 270, 90,  4, 4, 5,   '{}'),
  ('00000000-0000-4000-8000-000000000004', 'market',   'Son kullanma tarihi yaklaşan peynir, şarküteri ve mezelerden bir seçki. Hepsini soğuk zincirde saklıyoruz.',                           '21:00', '22:00', 300, 100, 2, 2, 40,  '{glutensiz}'),
  ('00000000-0000-4000-8000-000000000005', 'kafe',     'Gün içinde satılmayan vegan sandviç, poğaça ve tatlılarımız. Hepsi bitkisel içerikle hazırlanıyor.',                                   '18:30', '19:30', 165, 55,  5, 5, 120, '{vegan,vejetaryen}'),
  ('00000000-0000-4000-8000-000000000006', 'firin',    'Gün boyu açtığımız böreklerden kalanlar. Su böreği, kol böreği ya da ıspanaklı çıkabilir.',                                            '17:00', '18:00', 150, 50,  2, 2, 15,  '{vejetaryen}'),
  ('00000000-0000-4000-8000-000000000007', 'restoran', 'Akşam servisinden kalan ızgara ve pilav. Paketleri kapanıştan hemen önce hazırlıyoruz.',                                              '22:00', '23:00', 330, 110, 1, 1, 25,  '{}'),
  ('00000000-0000-4000-8000-000000000008', 'market',   'Görüntüsü kusurlu ama tazeliğini koruyan mevsim meyve ve sebzeleri. Kasayı her gün yeniden dolduruyoruz.',                             '20:00', '21:30', 210, 70,  3, 0, 180, '{vegan,vejetaryen,glutensiz}'),
  ('00000000-0000-4000-8000-000000000001', 'firin',    'Kapanışa yakın kalan tatlı çörek ve kurabiyeler. Ekmek paketinden ayrı hazırlanır.',                                                   '20:00', '21:00', 135, 45,  2, 2, 30,  '{vejetaryen}');

-- Eski, siparişsiz paketleri sil (yalnızca bu betiğin işletmelerinin).
create temp table _silinen on commit drop as
with del as (
  delete from public.bags b
  where b.business_id in (select id from _seed_isletme)
    and not exists (select 1 from public.orders o where o.bag_id = b.id)
  returning b.id
)
select id from del;

-- Bugünün paketlerini ekle (siparişi olduğu için korunan aynı paket varsa
-- tekrar ekleme).
create temp table _yeni on commit drop as
with bugun as (
  select (now() at time zone 'Europe/Istanbul')::date as d
),
ins as (
  insert into public.bags
    (business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
     teslim_baslangic, teslim_bitis, tarih, etiketler, olusturma_zamani)
  select
    p.business_id,
    case p.kategori
      when 'firin'    then 'Fırın sürpriz paketi'
      when 'pastane'  then 'Pastane sürpriz paketi'
      when 'restoran' then 'Restoran sürpriz paketi'
      when 'market'   then 'Market sürpriz paketi'
      else                 'Kafe sürpriz paketi'
    end,
    p.aciklama, p.normal, p.satis, p.adet,
    ((bugun.d + p.baslangic) at time zone 'Europe/Istanbul'),
    ((bugun.d + p.bitis)     at time zone 'Europe/Istanbul'),
    bugun.d,  -- trigger yeniden hesaplar
    p.etiketler,
    now() - make_interval(mins => p.dk_once)
  from _seed_paket p
  cross join bugun
  where not exists (
    select 1 from public.bags b
    where b.business_id = p.business_id
      and b.tarih = bugun.d
      and b.aciklama = p.aciklama
  )
  returning id, business_id, aciklama
)
select ins.id, p.kalan
from ins
join _seed_paket p
  on p.business_id = ins.business_id and p.aciklama = ins.aciklama;

-- kalan_adet insert'te adet'e eşitlenir; kısmen satılmış görünümü sonradan
-- (postgres olarak) ayarla. adet değişmediği için trigger tetiklenmez.
update public.bags b
set kalan_adet = y.kalan
from _yeni y
where b.id = y.id and b.kalan_adet <> y.kalan;

-- Sonuç tablosu.
select
  (select count(*) from public.businesses
    where id in (select id from _seed_isletme))      as isletme,
  (select count(*) from _silinen)                    as silinen_eski_paket,
  (select count(*) from _yeni)                       as eklenen_paket,
  (select count(*) from public.bags
    where business_id in (select id from _seed_isletme)
      and tarih = (now() at time zone 'Europe/Istanbul')::date) as bugunku_paket_toplam;

commit;
