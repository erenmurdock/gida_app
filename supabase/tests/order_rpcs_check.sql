-- =====================================================================
-- order_rpcs_check.sql: sipariş RPC'leri (create_order, cancel_order,
-- my_orders) ve puan verme (reviews RLS) için kendi kendine yeten
-- kontrol betiği (migration: *_order_rpcs.sql).
--
-- Kullanım: `order_rpcs` migration'ı push edildikten sonra Supabase SQL
-- Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/order_rpcs_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen rls_check.sql / read_rpcs_check.sql ile aynı: `begin`, test
--   verisini kendisi kurar, her kontrol kendi alt işleminde çalışır ve
--   geri alınır (kontroller birbirini etkilemez), GEÇTİ/KALDI satırları,
--   en üstte ÖZET, `rollback` (hiçbir iz kalmaz).
-- * Çok adımlı kontroller (`expect_seq_*`): adımlar 'kim:sql' biçiminde;
--   kim = postgres | anon | nosub (oturumsuz authenticated) | u1 | u2 | u3.
--   Adımlar aynı alt işlemde sırayla çalışır; son adım sayıyı döndürür
--   ya da beklenen hatayı verir.
-- * Saat: veriler `now()`'a göre kurulur; "bugünün" paketleri bugün
--   (Europe/Istanbul) başlamıştır, günün her saatinde çalışır.
-- * Eşzamanlılık (advisory kilit, FOR UPDATE) tek oturumda sınanamaz;
--   iki ayrı bağlantıdan elle denenmeli.
--
-- Kullanıcılar: u1 bizA ve bizK sahibi; u2 ve u3 müşteri.
-- İşletmeler:
--   bizA "Moda Fırını"     onaylı, ücretsiz dönemde (komisyon 0)
--   bizF "Fenerbahçe Fırın" onaylı, ücretsiz dönem bitti, oran 0,12
--   bizB "Gizli Pastane"   BEKLEMEDE
--   bizK "Kozyatağı Lokanta" onaylı (iptal / okuma verisi)
--   bizR "Reddedilen Kafe" sipariş sonrası REDDEDİLDİ
-- Paketler:
--   bagA1 A 150→60 ₺ adet 5   bugün, açık
--   bagA2 A 120→45 ₺ adet 3   bugün, açık
--   bagAsold A tükenmiş; bagAclosed A bitişe < 30 dk; bagAdun A dün
--   bagF1 F 200→80 ₺ adet 3   bugün, açık
--   bagB1 B onaysız işletme, bugün
--   bagK1 K 100→40 ₺ adet 5   YARIN (iptal süresi açık)
--   bagKlate K 1 saat sonra başlar (iptal süresi doldu)
--   bagKgel K 3 saat önce başladı, 1 saat önce bitti
--   bagR1 R yarın
-- Siparişler (doğrudan yazılır):
--   oK      u2 bagK1   odendi online alindi   adet 1  kod 111111
--   oK2     u2 bagK1   odendi teslimde bekliyor adet 2 kod 222222
--   oOther  u3 bagK1   odendi online          adet 1  kod 333333
--   oLate   u2 bagKlate odendi                 adet 1  kod 444444
--   oGel    u2 bagKgel odendi (bitiş geçti → gelmedi görünür) kod 555555
--   oTeslim u2 bagKgel teslim_edildi, puan 4   kod 666666
--   oTeslim2 u2 bagKgel teslim_edildi, puansız kod 777777
--   oR      u2 bagR1   odendi (işletme sonra reddedildi) kod 888888
--   oIptal  u2 bagA2   iptal_musteri adet 2 (günde 2 sınırına sayılmaz)
-- u2'nin siparişleri: 8 (aktif 4: oK, oK2, oLate, oR; geçmiş 4: oGel,
-- oTeslim, oTeslim2, oIptal).
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',         'a2000000-0000-4000-8000-000000000001'),
  ('u2',         'a2000000-0000-4000-8000-000000000002'),
  ('u3',         'a2000000-0000-4000-8000-000000000003'),
  ('bizA',       'b2000000-0000-4000-8000-00000000000a'),
  ('bizB',       'b2000000-0000-4000-8000-00000000000b'),
  ('bizF',       'b2000000-0000-4000-8000-00000000000f'),
  ('bizK',       'b2000000-0000-4000-8000-0000000000c1'),
  ('bizR',       'b2000000-0000-4000-8000-0000000000c2'),
  ('bagA1',      'c2000000-0000-4000-8000-0000000000a1'),
  ('bagA2',      'c2000000-0000-4000-8000-0000000000a2'),
  ('bagAsold',   'c2000000-0000-4000-8000-0000000000a3'),
  ('bagAclosed', 'c2000000-0000-4000-8000-0000000000a4'),
  ('bagAdun',    'c2000000-0000-4000-8000-0000000000a5'),
  ('bagF1',      'c2000000-0000-4000-8000-0000000000f1'),
  ('bagB1',      'c2000000-0000-4000-8000-0000000000b1'),
  ('bagK1',      'c2000000-0000-4000-8000-0000000000c1'),
  ('bagKlate',   'c2000000-0000-4000-8000-0000000000c2'),
  ('bagKgel',    'c2000000-0000-4000-8000-0000000000c3'),
  ('bagR1',      'c2000000-0000-4000-8000-0000000000d1'),
  ('oK',         'd2000000-0000-4000-8000-000000000001'),
  ('oK2',        'd2000000-0000-4000-8000-000000000002'),
  ('oOther',     'd2000000-0000-4000-8000-000000000003'),
  ('oLate',      'd2000000-0000-4000-8000-000000000004'),
  ('oGel',       'd2000000-0000-4000-8000-000000000005'),
  ('oTeslim',    'd2000000-0000-4000-8000-000000000006'),
  ('oTeslim2',   'd2000000-0000-4000-8000-000000000007'),
  ('oR',         'd2000000-0000-4000-8000-000000000008'),
  ('oIptal',     'd2000000-0000-4000-8000-000000000009');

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
  for r in select ad, id from pg_temp.rls_ids order by length(ad) desc loop
    p_sql := replace(p_sql, '{' || r.ad || '}', quote_literal(r.id::text) || '::uuid');
  end loop;
  return p_sql;
end;
$f$;

-- 'kim:sql' adımlarını çözer: rol, JWT claim'leri ve yer tutucusu
-- değiştirilmiş SQL. Rol değişince pg_temp'e dokunulmasın diye hepsi
-- ÖNCEDEN (postgres olarak) hesaplanır.
create function pg_temp.parse_steps(
  p_adimlar text[], out o_role text[], out o_claims text[], out o_sql text[]
)
language plpgsql
as $f$
declare
  v_adim text;
  v_kim  text;
begin
  o_role := '{}'; o_claims := '{}'; o_sql := '{}';
  foreach v_adim in array p_adimlar loop
    v_kim := btrim(left(v_adim, strpos(v_adim, ':') - 1));
    o_sql := o_sql || pg_temp.subst(substr(v_adim, strpos(v_adim, ':') + 1));
    if v_kim = 'postgres' then
      o_role := o_role || 'none'::text;
      o_claims := o_claims || ''::text;
    elsif v_kim = 'anon' then
      o_role := o_role || 'anon'::text;
      o_claims := o_claims || '{"role":"anon"}'::text;
    elsif v_kim = 'nosub' then
      o_role := o_role || 'authenticated'::text;
      o_claims := o_claims || '{"role":"authenticated"}'::text;
    else
      if pg_temp.id(v_kim) is null then
        raise exception 'bilinmeyen kullanıcı: %', v_kim;
      end if;
      o_role := o_role || 'authenticated'::text;
      o_claims := o_claims
        || json_build_object('sub', pg_temp.id(v_kim), 'role', 'authenticated')::text;
    end if;
  end loop;
end;
$f$;

-- Adımları sırayla çalıştırır; SON adım tek bir sayı döndürür ve
-- beklenene eşitse GEÇTİ.
create function pg_temp.expect_seq_count(p_kontrol text, p_adimlar text[], p_beklenen bigint)
returns void
language plpgsql
as $f$
declare
  v_role   text[];
  v_claims text[];
  v_sql    text[];
  v_n     bigint;
  v_i     integer := 0;
  v_state text;
  v_err   text;
begin
  select o_role, o_claims, o_sql into v_role, v_claims, v_sql
  from pg_temp.parse_steps(p_adimlar);
  begin
    for i in 1 .. cardinality(v_sql) loop
      v_i := i;
      perform set_config('request.jwt.claims', v_claims[i], true);
      perform set_config('role', v_role[i], true);
      if i = cardinality(v_sql) then
        execute v_sql[i] into v_n;
      else
        execute v_sql[i];
      end if;
    end loop;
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
      p_kontrol, 'KALDI', format('adım %s: beklenmeyen hata %s: %s', v_i, v_state, v_err)
    );
  end if;
end;
$f$;

-- SON adım p_sqlstate ile hata vermeli (önceki adımlar hatasız).
-- p_detail verilirse hata detayı (JSON) ona eşit olmalı.
create function pg_temp.expect_seq_error(
  p_kontrol text, p_adimlar text[], p_sqlstate text, p_detail text default null
)
returns void
language plpgsql
as $f$
declare
  v_role   text[];
  v_claims text[];
  v_sql    text[];
  v_i      integer := 0;
  v_state  text;
  v_err    text;
  v_detail text;
  v_ok     boolean;
begin
  select o_role, o_claims, o_sql into v_role, v_claims, v_sql
  from pg_temp.parse_steps(p_adimlar);
  begin
    for i in 1 .. cardinality(v_sql) loop
      v_i := i;
      perform set_config('request.jwt.claims', v_claims[i], true);
      perform set_config('role', v_role[i], true);
      execute v_sql[i];
    end loop;
    raise exception using errcode = 'P0001', message = '__rls_check_geri_al__';
  exception when others then
    get stacked diagnostics
      v_state  = returned_sqlstate,
      v_err    = message_text,
      v_detail = pg_exception_detail;
  end;

  v_ok := v_err <> '__rls_check_geri_al__'
          and v_state = p_sqlstate
          and v_i = cardinality(v_sql);
  if v_ok and p_detail is not null then
    begin
      v_ok := v_detail::jsonb = p_detail::jsonb;
    exception when others then
      v_ok := false;
    end;
  end if;

  insert into pg_temp.rls_results (kontrol, sonuc, ayrinti) values (
    p_kontrol,
    case when v_ok then 'GEÇTİ' else 'KALDI' end,
    case when v_err = '__rls_check_geri_al__'
         then format('%s hatası bekleniyordu ama adımlar çalıştı', p_sqlstate)
         else format('adım %s → %s: %s%s', v_i, v_state, v_err,
                     coalesce(' (detay ' || nullif(v_detail, '') || ')', '')) end
  );
end;
$f$;

-- Tek adımlı kısayollar.
create function pg_temp.expect_count(p_kontrol text, p_kim text, p_sql text, p_beklenen bigint)
returns void
language sql
as $f$
  select pg_temp.expect_seq_count(p_kontrol, array[p_kim || ':' || p_sql], p_beklenen);
$f$;

create function pg_temp.expect_error(
  p_kontrol text, p_kim text, p_sql text, p_sqlstate text, p_detail text default null
)
returns void
language sql
as $f$
  select pg_temp.expect_seq_error(p_kontrol, array[p_kim || ':' || p_sql], p_sqlstate, p_detail);
$f$;

-- ---------------------------------------------------------------------
-- Test verisi (postgres rolüyle; RLS uygulanmaz)
-- ---------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  (pg_temp.id('u1'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'order-u1@example.invalid', '{}', '{"ad":"Sahip"}', now(), now()),
  (pg_temp.id('u2'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'order-u2@example.invalid', '{}', '{"ad":"Müşteri İki"}', now(), now()),
  (pg_temp.id('u3'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'order-u3@example.invalid', '{}', '{"ad":"Müşteri Üç"}', now(), now());

insert into public.businesses (id, ad, adres, konum, kategori, durum,
                               commission_rate, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'Moda Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9857)'),
   'firin', 'onaylandi', 0.15, now(), now() + interval '1 month'),
  (pg_temp.id('bizF'), 'Fenerbahçe Fırın', 'Fenerbahçe, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0350 40.9700)'),
   'firin', 'onaylandi', 0.12, now() - interval '40 days', now() - interval '1 day'),
  (pg_temp.id('bizB'), 'Gizli Pastane', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9875)'),
   'pastane', 'beklemede', 0.15, null, null),
  (pg_temp.id('bizK'), 'Kozyatağı Lokanta', 'Kozyatağı, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.1000 40.9750)'),
   'restoran', 'onaylandi', 0.15, now(), null),
  (pg_temp.id('bizR'), 'Reddedilen Kafe', 'Göztepe, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0600 40.9780)'),
   'kafe', 'onaylandi', 0.15, now(), now() + interval '1 month');

insert into public.business_members (user_id, business_id, rol)
values (pg_temp.id('u1'), pg_temp.id('bizA'), 'sahip'),
       (pg_temp.id('u1'), pg_temp.id('bizK'), 'sahip');

-- s = bugün başlamış bir an: en geç şimdi, en erken bugünün 00:00'ı (İstanbul).
with t as (
  select greatest(
           now() - interval '1 hour',
           date_trunc('day', now() at time zone 'Europe/Istanbul') at time zone 'Europe/Istanbul'
         ) as s
)
insert into public.bags (id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis)
select v.id, v.biz, v.baslik, '', v.normal, v.satis, v.adet, v.bas, v.bit
from t, lateral (values
  (pg_temp.id('bagA1'), pg_temp.id('bizA'), 'Ekmek paketi', 150::numeric, 60::numeric, 5,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagA2'), pg_temp.id('bizA'), 'Tatlı paketi', 120, 45, 3,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagAsold'), pg_temp.id('bizA'), 'Tükenen paket', 120, 50, 2,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagAclosed'), pg_temp.id('bizA'), 'Kapanan paket', 120, 55, 2,
   t.s, now() + interval '20 minutes'),
  (pg_temp.id('bagAdun'), pg_temp.id('bizA'), 'Dünkü paket', 120, 50, 2,
   now() - interval '1 day', now() - interval '1 day' + interval '3 hours'),
  (pg_temp.id('bagF1'), pg_temp.id('bizF'), 'Fırın paketi', 200, 80, 3,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagB1'), pg_temp.id('bizB'), 'Gizli paket', 100, 40, 2,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagK1'), pg_temp.id('bizK'), 'Yemek paketi', 100, 40, 5,
   now() + interval '1 day', now() + interval '1 day' + interval '1 hour'),
  (pg_temp.id('bagKlate'), pg_temp.id('bizK'), 'Akşam paketi', 100, 40, 2,
   now() + interval '1 hour', now() + interval '2 hours'),
  (pg_temp.id('bagKgel'), pg_temp.id('bizK'), 'Öğle paketi', 100, 40, 4,
   now() - interval '3 hours', now() - interval '1 hour'),
  (pg_temp.id('bagR1'), pg_temp.id('bizR'), 'Kahve paketi', 90, 30, 2,
   now() + interval '1 day', now() + interval '1 day' + interval '1 hour')
) as v(id, biz, baslik, normal, satis, adet, bas, bit);

insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           odeme_id, tutar, commission_rate, adet, teslim_zamani)
values
  (pg_temp.id('oK'),       pg_temp.id('bagK1'),    pg_temp.id('u2'), 'odendi',        'online',   'alindi',   'pay-k',   40, 0.15, 1, null),
  (pg_temp.id('oK2'),      pg_temp.id('bagK1'),    pg_temp.id('u2'), 'odendi',        'teslimde', 'bekliyor', null,      80, 0.15, 2, null),
  (pg_temp.id('oOther'),   pg_temp.id('bagK1'),    pg_temp.id('u3'), 'odendi',        'online',   'alindi',   'pay-o',   40, 0.15, 1, null),
  (pg_temp.id('oLate'),    pg_temp.id('bagKlate'), pg_temp.id('u2'), 'odendi',        'online',   'alindi',   'pay-l',   40, 0.15, 1, null),
  (pg_temp.id('oGel'),     pg_temp.id('bagKgel'),  pg_temp.id('u2'), 'odendi',        'online',   'alindi',   'pay-g',   40, 0.15, 1, null),
  (pg_temp.id('oTeslim'),  pg_temp.id('bagKgel'),  pg_temp.id('u2'), 'teslim_edildi', 'online',   'alindi',   'pay-t',   40, 0.15, 1, now() - interval '2 hours'),
  (pg_temp.id('oTeslim2'), pg_temp.id('bagKgel'),  pg_temp.id('u2'), 'teslim_edildi', 'online',   'alindi',   'pay-t2',  40, 0.15, 1, now() - interval '2 hours'),
  (pg_temp.id('oR'),       pg_temp.id('bagR1'),    pg_temp.id('u2'), 'odendi',        'online',   'alindi',   'pay-r',   30, 0.15, 1, null),
  (pg_temp.id('oIptal'),   pg_temp.id('bagA2'),    pg_temp.id('u2'), 'iptal_musteri', 'online',   'alindi',   'pay-i',   90, 0,    2, null);

insert into public.order_pickup_codes (order_id, teslim_kodu)
values (pg_temp.id('oK'), '111111'), (pg_temp.id('oK2'), '222222'),
       (pg_temp.id('oOther'), '333333'), (pg_temp.id('oLate'), '444444'),
       (pg_temp.id('oGel'), '555555'), (pg_temp.id('oTeslim'), '666666'),
       (pg_temp.id('oTeslim2'), '777777'), (pg_temp.id('oR'), '888888'),
       (pg_temp.id('oIptal'), '999999');

insert into public.reviews (order_id, puan) values (pg_temp.id('oTeslim'), 4);

-- Satılanlar (insert trigger kalan_adet'i adet'e eşitledi).
update public.bags set kalan_adet = 0 where id = pg_temp.id('bagAsold');
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagK1');    -- 5 − (1 + 2 + 1)
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagKlate'); -- 2 − 1
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagKgel');  -- 4 − 3
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagR1');    -- 2 − 1

-- Sipariş verildikten sonra işletme onaydan çıktı.
update public.businesses set durum = 'reddedildi' where id = pg_temp.id('bizR');

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
declare
  -- my_orders çıktısında yer almaması gereken sütun adları.
  c_gizli constant text := $g$array['commission_rate', 'free_until', 'onay_zamani',
                                    'yetkili_ad', 'vergi_no', 'iban', 'odeme_id',
                                    'user_id']$g$;
  c_fonk  constant text := $g$array['create_order', 'cancel_order', 'my_orders']$g$;
begin
  -- ===== yetkiler =====
  perform pg_temp.expect_count('yetki: PUBLIC''te sipariş fonksiyonlarının EXECUTE''u yok', 'postgres',
    format($q$select count(*) from pg_proc p, aclexplode(p.proacl) a
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and a.grantee = 0$q$, c_fonk), 0);
  perform pg_temp.expect_count('yetki: proacl açıkça yazılmış (varsayılan PUBLIC değil)', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and p.proacl is null$q$, c_fonk), 0);
  perform pg_temp.expect_count('yetki: anon hiçbirini çalıştıramaz', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and has_function_privilege('anon', p.oid, 'execute')$q$, c_fonk), 0);
  perform pg_temp.expect_count('yetki: authenticated üçünü de çalıştırır', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and has_function_privilege('authenticated', p.oid, 'execute')$q$, c_fonk), 3);
  perform pg_temp.expect_count('yetki: üçü de security definer ve search_path boş', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and p.prosecdef and 'search_path=""' = any (p.proconfig)$q$, c_fonk), 3);
  perform pg_temp.expect_count('yetki: orders.adet authenticated''a okunur', 'postgres',
    $q$select has_column_privilege('authenticated', 'public.orders', 'adet', 'SELECT')::int$q$, 1);
  perform pg_temp.expect_count('yetki: orders''a doğrudan insert/update yok', 'postgres',
    $q$select (has_table_privilege('authenticated', 'public.orders', 'INSERT')
            or has_any_column_privilege('authenticated', 'public.orders', 'UPDATE'))::int$q$, 0);
  perform pg_temp.expect_error('yetki: anon create_order çağıramaz', 'anon',
    $q$select public.create_order({bagA1}, p_odeme_id => 'pay')$q$, '42501');
  perform pg_temp.expect_error('yetki: anon cancel_order çağıramaz', 'anon',
    $q$select public.cancel_order({oK})$q$, '42501');
  perform pg_temp.expect_error('yetki: anon my_orders çağıramaz', 'anon',
    $q$select count(*) from public.my_orders()$q$, '42501');
  perform pg_temp.expect_error('oturum: sub''suz authenticated create_order → GA001', 'nosub',
    $q$select public.create_order({bagA1}, p_odeme_id => 'pay')$q$, 'GA001');
  perform pg_temp.expect_error('oturum: sub''suz authenticated cancel_order → GA001', 'nosub',
    $q$select public.cancel_order({oK})$q$, 'GA001');
  perform pg_temp.expect_error('oturum: sub''suz authenticated my_orders → GA001', 'nosub',
    $q$select count(*) from public.my_orders()$q$, 'GA001');

  -- ===== create_order: başarılı =====
  perform pg_temp.expect_seq_count('oluştur: stok −1 (5 → 4)', array[
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-1')$q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagA1}$q$], 4);
  perform pg_temp.expect_seq_count('oluştur: satır doğru (odendi, online, alindi, odeme_id, adet 1, tutar 60)', array[
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-1')$q$,
    $q$postgres: select count(*) from public.orders
       where bag_id = {bagA1} and user_id = {u2} and durum = 'odendi'
         and odeme_yontemi = 'online' and odeme_durumu = 'alindi' and odeme_id = 'pay-1'
         and adet = 1 and tutar = 60.00 and teslim_zamani is null$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: ücretsiz dönemde komisyon 0 (işletme oranı 0,15)', array[
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-1')$q$,
    $q$postgres: select count(*) from public.orders
       where bag_id = {bagA1} and user_id = {u2} and commission_rate = 0$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: teslim kodu tam 6 rakam', array[
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-1')$q$,
    $q$postgres: select count(*) from public.order_pickup_codes c
       join public.orders o on o.id = c.order_id
       where o.bag_id = {bagA1} and o.user_id = {u2} and c.teslim_kodu ~ '^[0-9]{6}$'$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: dönüş değeri siparişin id''si', array[
    $q$u2: select set_config('test.son', public.create_order({bagA1}, p_odeme_id => 'pay-1')::text, true)$q$,
    $q$postgres: select count(*) from public.orders
       where id = current_setting('test.son')::uuid and user_id = {u2} and bag_id = {bagA1}$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: ücretsiz dönem bitti → komisyon 0,12; adet 2 → tutar 160', array[
    $q$u2: select public.create_order({bagF1}, 2, p_odeme_id => 'pay-2')$q$,
    $q$postgres: select count(*) from public.orders
       where bag_id = {bagF1} and user_id = {u2} and commission_rate = 0.1200
         and tutar = 160.00 and adet = 2$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: adet 2 → stok −2 (3 → 1)', array[
    $q$u2: select public.create_order({bagF1}, 2, p_odeme_id => 'pay-2')$q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagF1}$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: teslimde → bekliyor, odeme_id null', array[
    $q$u2: select public.create_order({bagF1}, 1, 'teslimde')$q$,
    $q$postgres: select count(*) from public.orders
       where bag_id = {bagF1} and user_id = {u2} and odeme_yontemi = 'teslimde'
         and odeme_durumu = 'bekliyor' and odeme_id is null$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: my_orders yeni siparişi kodu ve işletmesiyle döndürür', array[
    $q$u2: select set_config('test.son', public.create_order({bagA1}, p_odeme_id => 'pay-1')::text, true)$q$,
    $q$u2: select count(*) from public.my_orders(current_setting('test.son')::uuid)
       where teslim_kodu ~ '^[0-9]{6}$' and gorunen_durum = 'odendi' and tutar = 60.00
         and birim_fiyat = 60.00 and normal_tutar = 150.00 and isletme_ad = 'Moda Fırını'$q$], 1);
  perform pg_temp.expect_seq_count('oluştur: işletme üyesi de (başka işletmeden) sipariş verebilir', array[
    $q$u1: select public.create_order({bagF1}, p_odeme_id => 'pay-u1')$q$,
    $q$postgres: select count(*) from public.orders where bag_id = {bagF1} and user_id = {u1}$q$], 1);

  -- ===== create_order: reddedilenler =====
  perform pg_temp.expect_error('hata: paket yok → GA002', 'u2',
    $q$select public.create_order(gen_random_uuid(), p_odeme_id => 'pay')$q$, 'GA002');
  perform pg_temp.expect_error('hata: onaysız (beklemede) işletme → GA003', 'u2',
    $q$select public.create_order({bagB1}, p_odeme_id => 'pay')$q$, 'GA003');
  perform pg_temp.expect_error('hata: reddedilmiş işletme → GA003', 'u2',
    $q$select public.create_order({bagR1}, p_odeme_id => 'pay')$q$, 'GA003');
  perform pg_temp.expect_error('hata: rezervasyon kapalı (bitişe < 30 dk) → GA004', 'u2',
    $q$select public.create_order({bagAclosed}, p_odeme_id => 'pay')$q$, 'GA004');
  perform pg_temp.expect_error('hata: dünün paketi → GA004', 'u2',
    $q$select public.create_order({bagAdun}, p_odeme_id => 'pay')$q$, 'GA004');
  perform pg_temp.expect_error('hata: yarının paketi → GA004', 'u2',
    $q$select public.create_order({bagK1}, p_odeme_id => 'pay')$q$, 'GA004');
  perform pg_temp.expect_error('hata: tükendi → GA005 {kalan_adet: 0}', 'u2',
    $q$select public.create_order({bagAsold}, p_odeme_id => 'pay')$q$, 'GA005',
    '{"kalan_adet": 0}');
  perform pg_temp.expect_seq_error('hata: istenenden az kaldı → GA005 {kalan_adet: 1}', array[
    $q$u2: select public.create_order({bagF1}, 2, p_odeme_id => 'pay')$q$,
    $q$u3: select public.create_order({bagF1}, 2, p_odeme_id => 'pay')$q$], 'GA005',
    '{"kalan_adet": 1}');
  perform pg_temp.expect_error('hata: online''da odeme_id yok → GA007', 'u2',
    $q$select public.create_order({bagA1})$q$, 'GA007');
  perform pg_temp.expect_error('hata: online''da odeme_id boşluk → GA007', 'u2',
    $q$select public.create_order({bagA1}, p_odeme_id => '   ')$q$, 'GA007');
  perform pg_temp.expect_error('hata: teslimde ama odeme_id verilmiş → GA007', 'u2',
    $q$select public.create_order({bagA1}, 1, 'teslimde', 'pay')$q$, 'GA007');
  perform pg_temp.expect_error('hata: adet 0 → 22023', 'u2',
    $q$select public.create_order({bagA1}, 0, p_odeme_id => 'pay')$q$, '22023');
  perform pg_temp.expect_error('hata: adet 3 → 22023', 'u2',
    $q$select public.create_order({bagA1}, 3, p_odeme_id => 'pay')$q$, '22023');

  -- ===== günde 2 kuralı =====
  perform pg_temp.expect_seq_error('günde 2: aynı işletmeden 3. paket reddedilir (farklı paketler)', array[
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-1')$q$,
    $q$u2: select public.create_order({bagA2}, p_odeme_id => 'pay-2')$q$,
    $q$u2: select public.create_order({bagA1}, p_odeme_id => 'pay-3')$q$], 'GA006',
    '{"onceki_adet": 2}');
  perform pg_temp.expect_seq_error('günde 2: 2 adetlik siparişten sonra 1 adet daha reddedilir', array[
    $q$u2: select public.create_order({bagA1}, 2, p_odeme_id => 'pay-1')$q$,
    $q$u2: select public.create_order({bagA2}, p_odeme_id => 'pay-2')$q$], 'GA006',
    '{"onceki_adet": 2}');
  perform pg_temp.expect_seq_count('günde 2: iptal edilen (oIptal, 2 adet) sayılmaz → 2 adet alınır', array[
    $q$u2: select public.create_order({bagA1}, 2, p_odeme_id => 'pay-1')$q$,
    $q$postgres: select count(*) from public.orders
       where user_id = {u2} and bag_id = {bagA1} and adet = 2 and durum = 'odendi'$q$], 1);
  perform pg_temp.expect_seq_count('günde 2: sınır işletme başına (A''dan 2 + F''den 1)', array[
    $q$u2: select public.create_order({bagA1}, 2, p_odeme_id => 'pay-1')$q$,
    $q$u2: select public.create_order({bagF1}, 1, p_odeme_id => 'pay-2')$q$,
    $q$postgres: select count(*) from public.orders where user_id = {u2} and bag_id = {bagF1}$q$], 1);
  perform pg_temp.expect_seq_count('günde 2: sınır kullanıcı başına (u2 2 aldı, u3 de alır)', array[
    $q$u2: select public.create_order({bagA1}, 2, p_odeme_id => 'pay-1')$q$,
    $q$u3: select public.create_order({bagA1}, 1, p_odeme_id => 'pay-2')$q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagA1}$q$], 2);
  perform pg_temp.expect_seq_error('günde 2: gelmedi ve teslim edilen sayılır', array[
    $q$postgres: insert into public.orders (bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                   tutar, commission_rate, adet)
                 values ({bagA1}, {u3}, 'gelmedi', 'online', 'alindi', 60, 0, 1)$q$,
    $q$postgres: insert into public.orders (bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                   tutar, commission_rate, adet, teslim_zamani)
                 values ({bagA2}, {u3}, 'teslim_edildi', 'online', 'alindi', 45, 0, 1, now())$q$,
    $q$u3: select public.create_order({bagA1}, p_odeme_id => 'pay')$q$], 'GA006',
    '{"onceki_adet": 2}');
  perform pg_temp.expect_seq_count('günde 2: iptalden sonra yeniden alınabilir', array[
    $q$u2: select set_config('test.son', public.create_order({bagA1}, 2, p_odeme_id => 'pay-1')::text, true)$q$,
    $q$postgres: update public.orders set durum = 'iptal_musteri'
                 where id = current_setting('test.son')::uuid$q$,
    $q$u2: select public.create_order({bagA2}, 2, p_odeme_id => 'pay-2')$q$,
    $q$postgres: select count(*) from public.orders
       where user_id = {u2} and bag_id = {bagA2} and durum = 'odendi'$q$], 1);

  -- ===== cancel_order =====
  perform pg_temp.expect_seq_count('iptal: stok +1 (1 → 2)', array[
    $q$u2: select public.cancel_order({oK})$q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagK1}$q$], 2);
  perform pg_temp.expect_seq_count('iptal: durum iptal_musteri, online''da odeme_durumu alindi kalır', array[
    $q$u2: select public.cancel_order({oK})$q$,
    $q$postgres: select count(*) from public.orders
       where id = {oK} and durum = 'iptal_musteri' and odeme_durumu = 'alindi'$q$], 1);
  perform pg_temp.expect_seq_count('iptal: teslimde (adet 2) → stok +2, bekliyor kalır', array[
    $q$u2: select public.cancel_order({oK2})$q$,
    $q$postgres: select count(*) from public.orders o join public.bags b on b.id = o.bag_id
       where o.id = {oK2} and o.durum = 'iptal_musteri' and o.odeme_durumu = 'bekliyor'
         and b.kalan_adet = 3$q$], 1);
  perform pg_temp.expect_seq_error('iptal: ikinci iptal → GA009', array[
    $q$u2: select public.cancel_order({oK})$q$,
    $q$u2: select public.cancel_order({oK})$q$], 'GA009');
  perform pg_temp.expect_seq_count('iptal: ikinci iptal denemesi stoğu artırmaz', array[
    $q$u2: select public.cancel_order({oK})$q$,
    $q$u2: do $d$ begin perform public.cancel_order({oK});
                 exception when sqlstate 'GA009' then null; end $d$ $q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagK1}$q$], 2);
  perform pg_temp.expect_error('iptal: başkasının siparişi → GA008', 'u2',
    $q$select public.cancel_order({oOther})$q$, 'GA008');
  perform pg_temp.expect_error('iptal: işletme sahibi müşterinin siparişini iptal edemez → GA008', 'u1',
    $q$select public.cancel_order({oK})$q$, 'GA008');
  perform pg_temp.expect_error('iptal: olmayan sipariş → GA008', 'u2',
    $q$select public.cancel_order(gen_random_uuid())$q$, 'GA008');
  perform pg_temp.expect_error('iptal: teslim başlangıcına < 2 saat → GA010', 'u2',
    $q$select public.cancel_order({oLate})$q$, 'GA010');
  perform pg_temp.expect_error('iptal: bitişi geçmiş (gelmedi görünen) → GA009', 'u2',
    $q$select public.cancel_order({oGel})$q$, 'GA009');
  perform pg_temp.expect_error('iptal: teslim edilmiş → GA009', 'u2',
    $q$select public.cancel_order({oTeslim})$q$, 'GA009');
  perform pg_temp.expect_error('iptal: zaten iptal edilmiş → GA009', 'u2',
    $q$select public.cancel_order({oIptal})$q$, 'GA009');
  perform pg_temp.expect_seq_count('iptal: create_order ile oluşturulan sipariş iptal edilemez (bugün, < 2 saat)', array[
    $q$u2: select set_config('test.son', public.create_order({bagA1}, p_odeme_id => 'pay-1')::text, true)$q$,
    $q$u2: do $d$ begin perform public.cancel_order(current_setting('test.son')::uuid);
                 raise exception 'iptal edildi'; exception when sqlstate 'GA010' then null; end $d$ $q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagA1}$q$], 4);

  -- ===== my_orders: yalnızca kendi siparişleri =====
  perform pg_temp.expect_count('oku: u2''nin 8 siparişi', 'u2',
    $q$select count(*) from public.my_orders()$q$, 8);
  perform pg_temp.expect_count('oku: aktif 4 (oK, oK2, oLate, oR)', 'u2',
    $q$select count(*) from public.my_orders(p_aktif => true)
       where id in ({oK}, {oK2}, {oLate}, {oR})$q$, 4);
  perform pg_temp.expect_count('oku: aktif toplam 4', 'u2',
    $q$select count(*) from public.my_orders(p_aktif => true)$q$, 4);
  perform pg_temp.expect_count('oku: geçmiş 4 (gelmedi, 2 teslim, iptal)', 'u2',
    $q$select count(*) from public.my_orders(p_aktif => false)$q$, 4);
  perform pg_temp.expect_count('oku: başkasının siparişi (oOther) yok', 'u2',
    $q$select count(*) from public.my_orders() where id = {oOther}$q$, 0);
  perform pg_temp.expect_count('oku: id ile başkasının siparişi boş döner', 'u2',
    $q$select count(*) from public.my_orders({oOther})$q$, 0);
  perform pg_temp.expect_count('oku: u3 yalnızca kendi siparişini görür', 'u3',
    $q$select count(*) from public.my_orders() where id = {oOther} and teslim_kodu = '333333'$q$, 1);
  perform pg_temp.expect_count('oku: u3 toplam 1', 'u3',
    $q$select count(*) from public.my_orders()$q$, 1);
  perform pg_temp.expect_count('oku: id ile tek sipariş ve kendi kodu', 'u2',
    $q$select count(*) from public.my_orders({oK}) where teslim_kodu = '111111'$q$, 1);

  -- ===== teslim kodu işletmeye görünmez =====
  perform pg_temp.expect_count('kod: işletme sahibi (u1) my_orders''ta müşterinin siparişini görmez', 'u1',
    $q$select count(*) from public.my_orders()$q$, 0);
  perform pg_temp.expect_count('kod: işletme sahibi id ile de göremez', 'u1',
    $q$select count(*) from public.my_orders({oK})$q$, 0);
  perform pg_temp.expect_count('kod: işletme sahibi order_pickup_codes''u okuyamaz (RLS)', 'u1',
    $q$select count(*) from public.order_pickup_codes where order_id = {oK}$q$, 0);
  perform pg_temp.expect_count('kod: kontrol — sahibi sipariş satırını görür (RLS üye politikası)', 'u1',
    $q$select count(*) from public.orders where id = {oK}$q$, 1);

  -- ===== gizli sütun yok =====
  perform pg_temp.expect_count('gizli: my_orders satır anahtarlarında yasak ad yok', 'u2',
    format($q$select count(*) from public.my_orders() n, jsonb_object_keys(to_jsonb(n)) k
       where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('gizli: my_orders tam 24 sütun', 'u2',
    $q$select count(*) from jsonb_object_keys(
         (select to_jsonb(n) from public.my_orders() n limit 1))$q$, 24);
  perform pg_temp.expect_count('gizli: katalog — order_listing tipinde yasak ad yok', 'postgres',
    format($q$select count(*) from pg_attribute a
       where a.attrelid = (select typrelid from pg_type where oid = 'public.order_listing'::regtype)
         and a.attnum > 0 and not a.attisdropped
         and a.attname = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_error('gizli: müşteri orders.commission_rate okuyamaz', 'u2',
    $q$select count(commission_rate) from public.orders$q$, '42501');

  -- ===== türetilmiş gelmedi =====
  perform pg_temp.expect_count('gelmedi: bitişi geçmiş odendi → gorunen_durum gelmedi, durum odendi', 'u2',
    $q$select count(*) from public.my_orders({oGel})
       where durum = 'odendi' and gorunen_durum = 'gelmedi'$q$, 1);
  perform pg_temp.expect_count('gelmedi: tablo güncellenmedi (hâlâ odendi)', 'postgres',
    $q$select count(*) from public.orders where id = {oGel} and durum = 'odendi'$q$, 1);
  perform pg_temp.expect_count('gelmedi: bitişi gelmemiş odendi → odendi', 'u2',
    $q$select count(*) from public.my_orders() where id in ({oK}, {oLate}, {oR})
       and gorunen_durum = 'odendi'$q$, 3);
  perform pg_temp.expect_count('gelmedi: teslim edilen ve iptal aynen', 'u2',
    $q$select count(*) from public.my_orders()
       where (id = {oTeslim} and gorunen_durum = 'teslim_edildi')
          or (id = {oIptal} and gorunen_durum = 'iptal_musteri')$q$, 2);

  -- ===== içerik =====
  perform pg_temp.expect_count('içerik: verdiği puan (4) ve teslim zamanı', 'u2',
    $q$select count(*) from public.my_orders({oTeslim})
       where puan = 4 and teslim_zamani is not null$q$, 1);
  perform pg_temp.expect_count('içerik: puansız siparişte puan null', 'u2',
    $q$select count(*) from public.my_orders({oTeslim2}) where puan is null$q$, 1);
  perform pg_temp.expect_count('içerik: adet 2 → tutar 80, birim 40, indirimsiz 200', 'u2',
    $q$select count(*) from public.my_orders({oK2})
       where adet = 2 and tutar = 80.00 and birim_fiyat = 40.00 and normal_tutar = 200.00
         and odeme_yontemi = 'teslimde' and odeme_durumu = 'bekliyor'$q$, 1);
  perform pg_temp.expect_count('içerik: paket ve işletme alanları (konum dahil)', 'u2',
    $q$select count(*) from public.my_orders({oK})
       where bag_id = {bagK1} and business_id = {bizK} and baslik = 'Yemek paketi'
         and isletme_ad = 'Kozyatağı Lokanta' and isletme_adres = 'Kozyatağı, Kadıköy'
         and kategori = 'restoran' and abs(lat - 40.9750) < 1e-6 and abs(lng - 29.1000) < 1e-6
         and teslim_bitis > teslim_baslangic and tarih is not null$q$, 1);
  perform pg_temp.expect_count('içerik: onaydan çıkmış işletmenin siparişi geçmişte görünür', 'u2',
    $q$select count(*) from public.my_orders({oR})
       where isletme_ad = 'Reddedilen Kafe' and teslim_kodu = '888888'$q$, 1);
  perform pg_temp.expect_count('içerik: kontrol — o işletme tabloda müşteriye görünmez (RLS)', 'u2',
    $q$select count(*) from public.businesses where id = {bizR}$q$, 0);
  perform pg_temp.expect_count('sıra: ilk satır en erken başlayan aktif (oLate)', 'u2',
    $q$select count(*) from public.my_orders() with ordinality
       where ordinality = 1 and id = {oLate}$q$, 1);
  perform pg_temp.expect_count('sıra: aktifler geçmişlerden önce', 'u2',
    $q$select count(*) from (
         select gorunen_durum = 'odendi' as aktif,
                lag(gorunen_durum = 'odendi') over (order by ordinality) as onceki
         from public.my_orders() with ordinality
       ) s where s.aktif and not s.onceki$q$, 0);

  -- ===== puan verme: reviews RLS (ek RPC yok) =====
  perform pg_temp.expect_seq_count('puan: kendi teslim edilen siparişine puan verir, my_orders''ta görünür', array[
    $q$u2: insert into public.reviews (order_id, puan) values ({oTeslim2}, 5)$q$,
    $q$u2: select count(*) from public.my_orders({oTeslim2}) where puan = 5$q$], 1);
  perform pg_temp.expect_error('puan: ikinci puan → 23505 (AlreadyRated)', 'u2',
    $q$insert into public.reviews (order_id, puan) values ({oTeslim}, 5)$q$, '23505');
  perform pg_temp.expect_error('puan: teslim edilmemiş sipariş → 42501 (NotRateable)', 'u2',
    $q$insert into public.reviews (order_id, puan) values ({oGel}, 5)$q$, '42501');
  perform pg_temp.expect_error('puan: başkasının siparişi → 42501', 'u3',
    $q$insert into public.reviews (order_id, puan) values ({oTeslim2}, 5)$q$, '42501');
  perform pg_temp.expect_error('puan: 6 → 23514', 'u2',
    $q$insert into public.reviews (order_id, puan) values ({oTeslim2}, 6)$q$, '23514');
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
