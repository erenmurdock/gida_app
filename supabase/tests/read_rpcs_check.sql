-- =====================================================================
-- read_rpcs_check.sql: okuma RPC'leri ve görünümleri için kendi kendine
-- yeten kontrol betiği (migration: *_read_rpcs.sql).
--
-- Kullanım: `read_rpcs` migration'ı push edildikten sonra Supabase SQL
-- Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/read_rpcs_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen rls_check.sql ile aynı: `begin`, test verisini kendisi kurar,
--   her kontrol kendi alt işleminde ilgili rolle çalışır, GEÇTİ/KALDI
--   satırları, en üstte ÖZET, `rollback` (hiçbir iz kalmaz).
-- * "Bugün" Europe/Istanbul günüdür. Paketler bugünün içinde kalacak
--   biçimde `now()`'a göre kurulur; Türkiye saatiyle 23:30–00:00 arası
--   bazı paketler yarına taşabilir, ilk kontrol bunu uyarır.
--
-- Kullanıcı konumu (C): Moda, 40.9830 N 29.0250 E.
-- İşletmeler:
--   bizA "Moda Fırını"   firin    onaylı     ~300 m
--   bizB "Gizli Pastane" pastane  BEKLEMEDE  ~500 m (u1 sahibi)
--   bizD "Deneme Butik"  pastane  onaylı     ~1,5 km
--   bizC "Uzak Lokanta"  restoran onaylı     ~20 km
-- Paketler (bugün, aksi yazmıyorsa):
--   bagA1      A  60 ₺  şimdi açık, rezerve edilebilir   {vejetaryen}
--   bagA2      A  45 ₺  10 dk sonra başlar               {vegan,vejetaryen}
--   bagAsold   A  50 ₺  tükenmiş (kalan 0)
--   bagAclosed A  55 ₺  rezervasyon kapandı (bitişe < 30 dk)
--   bagAdun    A  dün      bagAyarin A  yarın
--   bagD1      D  80 ₺  10 dk sonra başlar               {glutensiz}
--   bagC1      C  90 ₺  şimdi açık (yarıçap dışı)
--   bagB1      B  40 ₺  şimdi açık (onaysız işletme)
-- Puanlar: A → 5 (dünkü paket) + 4 (bugünkü) = 4,50 / 2; D → yok;
--          B → 3 (onaysız; hiçbir yerde görünmemeli).
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',         'a1000000-0000-4000-8000-000000000001'),
  ('u2',         'a1000000-0000-4000-8000-000000000002'),
  ('bizA',       'b1000000-0000-4000-8000-00000000000a'),
  ('bizB',       'b1000000-0000-4000-8000-00000000000b'),
  ('bizC',       'b1000000-0000-4000-8000-00000000000c'),
  ('bizD',       'b1000000-0000-4000-8000-00000000000d'),
  ('bagA1',      'c1000000-0000-4000-8000-0000000000a1'),
  ('bagA2',      'c1000000-0000-4000-8000-0000000000a2'),
  ('bagAsold',   'c1000000-0000-4000-8000-0000000000a3'),
  ('bagAclosed', 'c1000000-0000-4000-8000-0000000000a4'),
  ('bagAdun',    'c1000000-0000-4000-8000-0000000000a5'),
  ('bagAyarin',  'c1000000-0000-4000-8000-0000000000a6'),
  ('bagB1',      'c1000000-0000-4000-8000-0000000000b1'),
  ('bagC1',      'c1000000-0000-4000-8000-0000000000c1'),
  ('bagD1',      'c1000000-0000-4000-8000-0000000000d1'),
  ('o1',         'd1000000-0000-4000-8000-000000000001'),
  ('o2',         'd1000000-0000-4000-8000-000000000002'),
  ('o3',         'd1000000-0000-4000-8000-000000000003');

create temp table rls_results (
  no      serial primary key,
  kontrol text not null,
  sonuc   text not null,
  ayrinti text
);

create function pg_temp.id(p_ad text)
returns uuid
language sql
stable
as $f$
  select id from pg_temp.rls_ids where ad = p_ad;
$f$;

-- {ad} yer tutucularını uuid sabitleriyle değiştirir.
create function pg_temp.subst(p_sql text)
returns text
language plpgsql
as $f$
declare
  r record;
begin
  for r in select ad, id from pg_temp.rls_ids loop
    p_sql := replace(p_sql, '{' || r.ad || '}', quote_literal(r.id::text) || '::uuid');
  end loop;
  return p_sql;
end;
$f$;

-- Çağıranı `p_kim` yapar: 'postgres' (rol değişmez), 'anon' ya da
-- u1/u2 (authenticated). is_local = true: alt işlem geri alınınca rol
-- de postgres'e döner.
create function pg_temp.login(p_kim text)
returns void
language plpgsql
as $f$
begin
  if p_kim = 'postgres' then
    return;
  elsif p_kim = 'anon' then
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
    perform set_config('role', 'anon', true);
  else
    perform set_config(
      'request.jwt.claims',
      json_build_object('sub', pg_temp.id(p_kim), 'role', 'authenticated')::text,
      true
    );
    perform set_config('role', 'authenticated', true);
  end if;
end;
$f$;

-- p_sql tek bir sayı döndürür; beklenen değere eşitse GEÇTİ.
create function pg_temp.expect_count(p_kontrol text, p_kim text, p_sql text, p_beklenen bigint)
returns void
language plpgsql
as $f$
declare
  v_sql   text := pg_temp.subst(p_sql);
  v_n     bigint;
  v_state text;
  v_err   text;
begin
  begin
    perform pg_temp.login(p_kim);
    execute v_sql into v_n;
    raise exception using errcode = 'P0001', message = '__rls_check_geri_al__';
  exception when others then
    v_state := sqlstate;
    v_err := sqlerrm;
  end;

  if v_err = '__rls_check_geri_al__' then
    insert into pg_temp.rls_results (kontrol, sonuc, ayrinti) values (
      p_kontrol,
      case when v_n is not distinct from p_beklenen then 'GEÇTİ' else 'KALDI' end,
      format('beklenen %s, gelen %s', p_beklenen, coalesce(v_n::text, 'null'))
    );
  else
    insert into pg_temp.rls_results (kontrol, sonuc, ayrinti) values (
      p_kontrol, 'KALDI', format('beklenmeyen hata %s: %s', v_state, v_err)
    );
  end if;
end;
$f$;

-- p_sql belirtilen SQLSTATE ile hata vermeli (22023 = geçersiz parametre).
create function pg_temp.expect_error(p_kontrol text, p_kim text, p_sql text, p_sqlstate text)
returns void
language plpgsql
as $f$
declare
  v_sql   text := pg_temp.subst(p_sql);
  v_state text;
  v_err   text;
begin
  begin
    perform pg_temp.login(p_kim);
    execute v_sql;
    raise exception using errcode = 'P0001', message = '__rls_check_geri_al__';
  exception when others then
    v_state := sqlstate;
    v_err := sqlerrm;
  end;

  insert into pg_temp.rls_results (kontrol, sonuc, ayrinti) values (
    p_kontrol,
    case when v_state = p_sqlstate and v_err <> '__rls_check_geri_al__'
         then 'GEÇTİ' else 'KALDI' end,
    case when v_err = '__rls_check_geri_al__'
         then format('%s hatası bekleniyordu ama sorgu çalıştı', p_sqlstate)
         else format('%s: %s', v_state, v_err) end
  );
end;
$f$;

-- ---------------------------------------------------------------------
-- Test verisi (postgres rolüyle; RLS uygulanmaz)
-- ---------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  (pg_temp.id('u1'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'read-u1@example.invalid', '{}', '{"ad":"Sahip B"}', now(), now()),
  (pg_temp.id('u2'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'read-u2@example.invalid', '{}', '{"ad":"Müşteri"}', now(), now());

insert into public.businesses (id, ad, adres, konum, kategori, durum, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'Moda Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9857)'),
   'firin', 'onaylandi', now(), now() + interval '1 month'),
  (pg_temp.id('bizB'), 'Gizli Pastane', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9875)'),
   'pastane', 'beklemede', null, null),
  (pg_temp.id('bizD'), 'Deneme Butik', 'Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9965)'),
   'pastane', 'onaylandi', now(), now() + interval '1 month'),
  (pg_temp.id('bizC'), 'Uzak Lokanta', 'Sarıyer',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 41.1630)'),
   'restoran', 'onaylandi', now(), now() + interval '1 month');

insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
values (pg_temp.id('bizA'), 'Sahip A', '1234567890', 'TR000000000000000000000001');

insert into public.business_members (user_id, business_id, rol)
values (pg_temp.id('u1'), pg_temp.id('bizB'), 'sahip');

-- s = bugün başlamış bir an: en geç şimdi, en erken bugünün 00:00'ı (İstanbul).
with t as (
  select greatest(
           now() - interval '1 hour',
           date_trunc('day', now() at time zone 'Europe/Istanbul') at time zone 'Europe/Istanbul'
         ) as s
)
insert into public.bags (id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis, etiketler)
select v.id, v.biz, v.baslik, v.aciklama, v.normal, v.satis, v.adet, v.bas, v.bit, v.etiket
from t, lateral (values
  (pg_temp.id('bagA1'), pg_temp.id('bizA'), 'Ekmek paketi', 'Günün ekmek ve poğaçaları.',
   150::numeric, 60::numeric, 5, t.s, now() + interval '3 hours', '{vejetaryen}'::text[]),
  (pg_temp.id('bagA2'), pg_temp.id('bizA'), 'Tatlı paketi', 'Tatlı çörek ve kurabiyeler.',
   120, 45, 3, now() + interval '10 minutes', now() + interval '2 hours', '{vegan,vejetaryen}'),
  (pg_temp.id('bagAsold'), pg_temp.id('bizA'), 'Tükenen paket', 'Simit.',
   120, 50, 2, t.s, now() + interval '3 hours', '{}'),
  (pg_temp.id('bagAclosed'), pg_temp.id('bizA'), 'Kapanan paket', 'Simit.',
   120, 55, 2, t.s, now() + interval '20 minutes', '{}'),
  (pg_temp.id('bagAdun'), pg_temp.id('bizA'), 'Dünkü paket', 'Simit.',
   120, 50, 2, now() - interval '1 day', now() - interval '1 day' + interval '1 hour', '{}'),
  (pg_temp.id('bagAyarin'), pg_temp.id('bizA'), 'Yarınki paket', 'Simit.',
   120, 50, 2, now() + interval '1 day', now() + interval '1 day' + interval '1 hour', '{}'),
  (pg_temp.id('bagD1'), pg_temp.id('bizD'), 'Pasta paketi', 'Pasta dilimleri ve kurabiyeler.',
   200, 80, 2, now() + interval '10 minutes', now() + interval '3 hours', '{glutensiz}'),
  (pg_temp.id('bagC1'), pg_temp.id('bizC'), 'Yemek paketi', 'Günün yemekleri.',
   270, 90, 2, t.s, now() + interval '3 hours', '{}'),
  (pg_temp.id('bagB1'), pg_temp.id('bizB'), 'Gizli paket', 'Pasta.',
   100, 40, 2, t.s, now() + interval '3 hours', '{}')
) as v(id, biz, baslik, aciklama, normal, satis, adet, bas, bit, etiket);

-- Tükenen paket (insert trigger kalan_adet'i adet'e eşitledi).
update public.bags set kalan_adet = 0 where id = pg_temp.id('bagAsold');

-- Puanlı, teslim edilmiş siparişler (user_id null: hesap silinmiş gibi).
insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           tutar, commission_rate, teslim_zamani)
values
  (pg_temp.id('o1'), pg_temp.id('bagAdun'), null, 'teslim_edildi', 'online', 'alindi', 50, 0, now()),
  (pg_temp.id('o2'), pg_temp.id('bagA1'),   null, 'teslim_edildi', 'online', 'alindi', 60, 0, now()),
  (pg_temp.id('o3'), pg_temp.id('bagB1'),   null, 'teslim_edildi', 'online', 'alindi', 40, 0, now());

insert into public.reviews (order_id, puan)
values (pg_temp.id('o1'), 5), (pg_temp.id('o2'), 4), (pg_temp.id('o3'), 3);

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
declare
  -- Hiçbir çıktıda yer almaması gereken sütun adları.
  c_gizli constant text := $g$array['commission_rate', 'free_until', 'onay_zamani',
                                    'yetkili_ad', 'vergi_no', 'iban', 'odeme_id',
                                    'teslim_kodu', 'user_id']$g$;
begin
  -- ===== ortam =====
  perform pg_temp.expect_count('ortam: Türkiye saati 23:30''dan önce (sonrasında paketler yarına taşabilir)', 'postgres',
    $q$select ((now() at time zone 'Europe/Istanbul')::time < time '23:30')::int$q$, 1);

  -- ===== yetkiler =====
  perform pg_temp.expect_count('yetki: PUBLIC''te hiçbir okuma fonksiyonunun EXECUTE''u yok', 'postgres',
    $q$select count(*) from pg_proc p, aclexplode(p.proacl) a
       where p.proname in ('business_rating', 'nearby_bags', 'search_bags')
         and p.pronamespace = 'public'::regnamespace
         and a.grantee = 0$q$, 0);
  perform pg_temp.expect_count('yetki: proacl açıkça yazılmış (varsayılan PUBLIC değil)', 'postgres',
    $q$select count(*) from pg_proc p
       where p.proname in ('business_rating', 'nearby_bags', 'search_bags')
         and p.pronamespace = 'public'::regnamespace
         and p.proacl is null$q$, 0);
  perform pg_temp.expect_count('yetki: anon ve authenticated üç fonksiyonu da çalıştırabilir', 'postgres',
    $q$select count(*) from pg_proc p, unnest(array['anon', 'authenticated']) r
       where p.proname in ('business_rating', 'nearby_bags', 'search_bags')
         and p.pronamespace = 'public'::regnamespace
         and has_function_privilege(r, p.oid, 'execute')$q$, 6);
  perform pg_temp.expect_count('yetki: yalnızca business_rating security definer', 'postgres',
    $q$select count(*) from pg_proc p
       where p.proname in ('business_rating', 'nearby_bags', 'search_bags')
         and p.pronamespace = 'public'::regnamespace
         and p.prosecdef$q$, 1);
  perform pg_temp.expect_count('yetki: görünümler security_invoker', 'postgres',
    $q$select count(*) from pg_class c
       where c.oid in ('public.bag_listings'::regclass, 'public.business_listings'::regclass)
         and 'security_invoker=true' = any (c.reloptions)$q$, 2);
  perform pg_temp.expect_count('yetki: anon görünümlere yalnızca SELECT', 'postgres',
    $q$select count(*) from unnest(array['public.bag_listings', 'public.business_listings']) v,
              unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE']) y
       where has_table_privilege('anon', v, y)$q$, 2);

  -- ===== anon çağırabiliyor =====
  perform pg_temp.expect_count('anon: nearby_bags bugünün 5 paketini döndürür (10 km)', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)$q$, 5);
  perform pg_temp.expect_count('anon: search_bags rezerve edilebilir 3 paketi döndürür', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250)$q$, 3);
  perform pg_temp.expect_count('anon: bag_listings id ile tek paket (detay)', 'anon',
    $q$select count(*) from public.bag_listings where id = {bagA1}$q$, 1);
  perform pg_temp.expect_count('anon: business_listings onaylı işletmeler', 'anon',
    $q$select count(*) from public.business_listings where id in ({bizA}, {bizB}, {bizC}, {bizD})$q$, 3);
  perform pg_temp.expect_count('authenticated: nearby_bags çağırır', 'u2',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)$q$, 5);
  perform pg_temp.expect_count('authenticated: search_bags çağırır', 'u2',
    $q$select count(*) from public.search_bags(40.9830, 29.0250)$q$, 3);

  -- ===== onaylanmamış işletme hiç dönmüyor =====
  perform pg_temp.expect_count('onaysız: nearby_bags (anon, 25 km)', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 25000) where business_id = {bizB}$q$, 0);
  perform pg_temp.expect_count('onaysız: search_bags (anon, 25 km)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, 25000) where business_id = {bizB}$q$, 0);
  perform pg_temp.expect_count('onaysız: sahibi bile nearby_bags''de görmez', 'u1',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 25000) where business_id = {bizB}$q$, 0);
  perform pg_temp.expect_count('onaysız: sahibi bile bag_listings''de görmez (RLS gösterse de)', 'u1',
    $q$select count(*) from public.bag_listings where id = {bagB1}$q$, 0);
  perform pg_temp.expect_count('onaysız: sahibi bile business_listings''de görmez', 'u1',
    $q$select count(*) from public.business_listings where id = {bizB}$q$, 0);
  perform pg_temp.expect_count('onaysız: kontrol — sahibi tabloda paketini görür (RLS)', 'u1',
    $q$select count(*) from public.bags where id = {bagB1}$q$, 1);
  perform pg_temp.expect_count('onaysız: business_rating puan sayısı 0 (puanı sızmaz)', 'anon',
    $q$select degerlendirme_sayisi from public.business_rating({bizB})$q$, 0);

  -- ===== yarıçap =====
  perform pg_temp.expect_count('yarıçap: 5 km''de uzak (20 km) işletme yok', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 5000) where business_id = {bizC}$q$, 0);
  perform pg_temp.expect_count('yarıçap: 25 km''de uzak işletme var', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 25000) where business_id = {bizC}$q$, 1);
  perform pg_temp.expect_count('yarıçap: 1 km''de yalnızca A (D ~1,5 km)', 'anon',
    $q$select count(distinct business_id) from public.nearby_bags(40.9830, 29.0250, 1000)$q$, 1);
  perform pg_temp.expect_count('yarıçap: mesafe_m ~300 m (A)', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)
       where id = {bagA1} and mesafe_m between 250 and 350$q$, 1);

  -- ===== mesafeye göre sıralı =====
  perform pg_temp.expect_count('sıra: nearby_bags mesafeye göre artan', 'anon',
    $q$select count(*) from (
         select mesafe_m, lag(mesafe_m) over (order by ordinality) as onceki
         from public.nearby_bags(40.9830, 29.0250, 25000) with ordinality
       ) s where s.onceki > s.mesafe_m$q$, 0);
  perform pg_temp.expect_count('sıra: ilk A, son C', 'anon',
    $q$select count(*) from (
         select business_id, ordinality, count(*) over () as n
         from public.nearby_bags(40.9830, 29.0250, 25000) with ordinality
       ) s where (s.ordinality = 1 and s.business_id = {bizA})
              or (s.ordinality = s.n and s.business_id = {bizC})$q$, 2);

  -- ===== puan =====
  perform pg_temp.expect_count('puan: A''nın her paketinde 4,50 / 2 (dünkü paketin puanı dahil)', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)
       where business_id = {bizA} and puan = 4.50 and degerlendirme_sayisi = 2$q$, 4);
  perform pg_temp.expect_count('puan: puanı olmayan D 0 / 0', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)
       where business_id = {bizD} and puan = 0 and degerlendirme_sayisi = 0$q$, 1);
  perform pg_temp.expect_count('puan: business_listings A 4,50 / 2', 'anon',
    $q$select count(*) from public.business_listings
       where id = {bizA} and puan = 4.50 and degerlendirme_sayisi = 2$q$, 1);
  perform pg_temp.expect_count('puan: business_rating tek satır döner (A)', 'anon',
    $q$select count(*) from public.business_rating({bizA})$q$, 1);
  perform pg_temp.expect_count('puan: business_rating yok işletme için 0', 'anon',
    $q$select degerlendirme_sayisi from public.business_rating(gen_random_uuid())$q$, 0);
  perform pg_temp.expect_error('puan: anon reviews''ı yine de okuyamaz', 'anon',
    $q$select count(*) from public.reviews$q$, '42501');

  -- ===== bugün =====
  perform pg_temp.expect_count('bugün: dünün ve yarının paketi nearby_bags''de yok', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 25000)
       where id in ({bagAdun}, {bagAyarin})$q$, 0);
  perform pg_temp.expect_count('bugün: dünün ve yarının paketi search_bags''de yok', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, 25000)
       where id in ({bagAdun}, {bagAyarin})$q$, 0);
  perform pg_temp.expect_count('bugün: bag_listings id ile dün/yarın paketi döner, bugun = false', 'anon',
    $q$select count(*) from public.bag_listings
       where id in ({bagAdun}, {bagAyarin}) and not bugun$q$, 2);
  perform pg_temp.expect_count('bugün: favoriler sorgusu (business_id + bugun) A''nın 4 paketi', 'anon',
    $q$select count(*) from public.bag_listings where business_id = {bizA} and bugun$q$, 4);

  -- ===== nearby / search farkı =====
  perform pg_temp.expect_count('nearby: tükenen ve rezervasyonu kapanan paketi döndürür', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250)
       where id in ({bagAsold}, {bagAclosed})$q$, 2);
  perform pg_temp.expect_count('search: tükenen ve rezervasyonu kapanan paketi döndürmez', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250)
       where id in ({bagAsold}, {bagAclosed})$q$, 0);

  -- ===== gizli sütun yok =====
  perform pg_temp.expect_count('gizli: nearby_bags satır anahtarları (21 sütun, yasak yok)', 'anon',
    format($q$select count(*) from public.nearby_bags(40.9830, 29.0250) n,
              jsonb_object_keys(to_jsonb(n)) k
       where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: nearby_bags tam 21 sütun', 'anon',
    $q$select count(*) from jsonb_object_keys(
         (select to_jsonb(n) from public.nearby_bags(40.9830, 29.0250) n limit 1))$q$, 21);
  perform pg_temp.expect_count('gizli: search_bags satır anahtarları', 'anon',
    format($q$select count(*) from public.search_bags(40.9830, 29.0250) n,
              jsonb_object_keys(to_jsonb(n)) k
       where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: bag_listings satır anahtarları', 'anon',
    format($q$select count(*) from public.bag_listings n, jsonb_object_keys(to_jsonb(n)) k
       where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: business_listings satır anahtarları', 'anon',
    format($q$select count(*) from public.business_listings n, jsonb_object_keys(to_jsonb(n)) k
       where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: katalog — görünüm ve tip sütunlarında yasak ad yok', 'postgres',
    format($q$select count(*) from pg_attribute a
       where a.attrelid in ('public.bag_listings'::regclass,
                            'public.business_listings'::regclass,
                            (select typrelid from pg_type where oid = 'public.bag_listing'::regtype))
         and a.attnum > 0 and not a.attisdropped
         and a.attname = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: katalog — fonksiyon dönüşlerinde yasak ad yok', 'postgres',
    format($q$select count(*) from pg_proc p, unnest(%s) g
       where p.proname in ('business_rating', 'nearby_bags', 'search_bags')
         and p.pronamespace = 'public'::regnamespace
         and pg_get_function_result(p.oid) like '%%' || g || '%%'$q$, c_gizli), 0);

  -- ===== arama filtreleri (tek tek) =====
  perform pg_temp.expect_count('ara metin: "FIRIN" → "Moda Fırını" (Türkçe I→ı)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'FIRIN')$q$, 2);
  perform pg_temp.expect_count('ara metin: "ÇÖREK" açıklamada', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'ÇÖREK')
       where id = {bagA2}$q$, 1);
  perform pg_temp.expect_count('ara metin: "kurabiye" iki işletmenin açıklamasında', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'kurabiye')$q$, 2);
  perform pg_temp.expect_count('ara metin: iki kelime VE ("  kurabiye   tatlı ")', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => '  kurabiye   tatlı ')
       where id = {bagA2}$q$, 1);
  perform pg_temp.expect_count('ara metin: iki kelime VE — yalnızca bir paket', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'kurabiye tatlı')$q$, 1);
  perform pg_temp.expect_count('ara metin: kategori adı "Pastane" (adda/açıklamada yok)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'pastane')
       where id = {bagD1}$q$, 1);
  perform pg_temp.expect_count('ara metin: eşleşmeyen kelime 0', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'pizza')$q$, 0);
  perform pg_temp.expect_count('ara metin: % joker değil', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => '%')$q$, 0);
  perform pg_temp.expect_count('ara metin: boş metin = filtre yok', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => '   ')$q$, 3);
  perform pg_temp.expect_count('ara kategori: {pastane}', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_kategoriler => '{pastane}')$q$, 1);
  perform pg_temp.expect_count('ara kategori: {firin,pastane}', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_kategoriler => '{firin,pastane}')$q$, 3);
  perform pg_temp.expect_count('ara kategori: boş dizi = hepsi', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_kategoriler => '{}')$q$, 3);
  perform pg_temp.expect_count('ara fiyat: en fazla 50 ₺ (dahil)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_max_fiyat => 50)$q$, 1);
  perform pg_temp.expect_count('ara fiyat: en fazla 60 ₺ (sınır dahil)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_max_fiyat => 60)$q$, 2);
  perform pg_temp.expect_count('ara şimdi alınabilir: yalnızca başlamış olan', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_simdi_alinabilir => true)
       where id = {bagA1}$q$, 1);
  perform pg_temp.expect_count('ara şimdi alınabilir: toplam 1', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_simdi_alinabilir => true)$q$, 1);
  perform pg_temp.expect_count('ara etiket: {vegan}', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_etiketler => '{vegan}')$q$, 1);
  perform pg_temp.expect_count('ara etiket: {vejetaryen}', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_etiketler => '{vejetaryen}')$q$, 2);
  perform pg_temp.expect_count('ara etiket: hepsi olmalı {vegan,glutensiz}', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_etiketler => '{vegan,glutensiz}')$q$, 0);
  perform pg_temp.expect_count('ara mesafe: 1 km', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, 1000)$q$, 2);
  perform pg_temp.expect_count('ara mesafe: 25 km (uzak işletme dahil)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, 25000)$q$, 4);
  perform pg_temp.expect_count('ara sıralama: fiyat — ilk en ucuz (45 ₺)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_siralama => 'fiyat')
       with ordinality where ordinality = 1 and id = {bagA2}$q$, 1);
  perform pg_temp.expect_count('ara sıralama: fiyat artan', 'anon',
    $q$select count(*) from (
         select satis_fiyati, lag(satis_fiyati) over (order by ordinality) as onceki
         from public.search_bags(40.9830, 29.0250, 25000, p_siralama => 'fiyat') with ordinality
       ) s where s.onceki > s.satis_fiyati$q$, 0);
  perform pg_temp.expect_count('ara sıralama: teslim saati — ilk en erken başlayan', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_siralama => 'teslim_saati')
       with ordinality where ordinality = 1 and id = {bagA1}$q$, 1);
  perform pg_temp.expect_count('ara sıralama: teslim saati eşitliğinde mesafe (A2 ~300 m, D1 ~1,5 km)', 'anon',
    $q$select count(*) from (
         select id, ordinality from public.search_bags(40.9830, 29.0250, p_siralama => 'teslim_saati')
         with ordinality
       ) s where (s.id = {bagA2} and s.ordinality = 2) or (s.id = {bagD1} and s.ordinality = 3)$q$, 2);
  perform pg_temp.expect_count('ara: filtreler birlikte (fırın + vejetaryen + 50 ₺)', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_metin => 'fırın',
         p_etiketler => '{vejetaryen}', p_max_fiyat => 50)$q$, 1);

  -- ===== geçersiz parametreler =====
  perform pg_temp.expect_error('hata: yarıçap 0', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 0)$q$, '22023');
  perform pg_temp.expect_error('hata: yarıçap 60000 (en fazla 50000)', 'anon',
    $q$select count(*) from public.nearby_bags(40.9830, 29.0250, 60000)$q$, '22023');
  perform pg_temp.expect_error('hata: enlem 100', 'anon',
    $q$select count(*) from public.nearby_bags(100, 29.0250)$q$, '22023');
  perform pg_temp.expect_error('hata: konum null', 'anon',
    $q$select count(*) from public.nearby_bags(null, null)$q$, '22023');
  perform pg_temp.expect_error('hata: search_bags yarıçap doğrulaması ortak', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, -5)$q$, '22023');
  perform pg_temp.expect_error('hata: bilinmeyen sıralama', 'anon',
    $q$select count(*) from public.search_bags(40.9830, 29.0250, p_siralama => 'x')$q$, '22023');
end;
$$;

-- ---------------------------------------------------------------------
-- Sonuç (ÖZET en üstte)
-- ---------------------------------------------------------------------
select no, kontrol, sonuc, ayrinti
from pg_temp.rls_results
union all
select 0,
       format('ÖZET: %s kontrol, %s kaldı', count(*), count(*) filter (where sonuc = 'KALDI')),
       case when bool_and(sonuc = 'GEÇTİ') then 'GEÇTİ' else 'KALDI' end,
       null
from pg_temp.rls_results
order by no;

rollback;
