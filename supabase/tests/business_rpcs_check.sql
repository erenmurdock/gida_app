-- =====================================================================
-- business_rpcs_check.sql: işletme tarafı RPC'leri ve paket kuralları
-- için kendi kendine yeten kontrol betiği (migration: *_business_rpcs.sql).
--
-- Kullanım: `business_rpcs` migration'ı push edildikten sonra Supabase SQL
-- Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/business_rpcs_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen order_rpcs_check.sql ile aynı: `begin`, test verisini kendisi
--   kurar, her kontrol kendi alt işleminde çalışır ve geri alınır, GEÇTİ/
--   KALDI satırları, en üstte ÖZET, `rollback` (hiçbir iz kalmaz).
-- * Adımlar 'kim:sql'; kim = postgres | anon | nosub (oturumsuz
--   authenticated) | adm | u1 … u6.
-- * Saat: veriler `now()`'a göre kurulur; günün her saatinde çalışır.
--   Tek istisna gece yarısından sonraki ilk 2 dakika ("bitmiş ama bugünkü
--   paket" kurulamaz). now() tüm betikte sabittir (tek transaction).
-- * Eşzamanlılık (advisory kilit, FOR UPDATE) tek oturumda sınanamaz.
--
-- Kullanıcılar: adm admin; u1 bizA sahibi; u2 bizA çalışanı; u3 "Deniz
--   Kaya" ve u4 "Ece" müşteri; u5 bizF ve bizP sahibi; u6 "Yeni Sahip"
--   (başvuru yapan, işletmesiz).
-- İşletmeler:
--   bizA "Moda Fırını"      onaylı, ücretsiz dönemde, oran 0,15
--   bizF "Fenerbahçe Fırın" onaylı, ücretsiz dönem bitti, oran 0,12
--   bizP "Bekleyen Pastane" BEKLEMEDE
-- Paketler:
--   bagA1    A 150→60 adet 5  bugün, açık (satılan 4)
--   bagA2    A 120→45 adet 3  bugün, açık (satış yok)
--   bagAeski A 120→50 adet 4  bugün, teslimi 1 dk önce bitti
--   bagAdun  A dün
--   bagAgec  A bugün, teslimi henüz başlamadı
--   bagF1    F 200→80 bugün, açık
--   bagFmart F 10.03.2026; bagFnisan F 02.04.2026 (kazanç verisi)
--   bagP1    P bugün (onaysız işletme)
-- Siparişler (bizA):
--   oA1 u3 bagA1 odendi online          kod 111111
--   oA2 u4 bagA1 odendi teslimde adet 2 kod 222222
--   oA3 u3 bagA1 teslim_edildi          kod 333333
--   oA4 u4 bagA1 iptal_musteri, iade    kod 444444
--   oG1 u3 bagAeski odendi online  (bitiş geçti → gelmedi) kod 555555
--   oG2 u4 bagAeski odendi teslimde (bitiş geçti)           kod 666666
--   oD1 u3 bagAdun  odendi online  (dün)                    kod 777777
--   oE1 u3 bagAgec  odendi online  (erken)                  kod 888888
-- Siparişler (bizF):
--   oFx u3 bagF1 odendi online kod 999999
--   Mart 2026 (bagFmart, 80 ₺/adet):
--     oF1 teslim_edildi online   80  oran 0,12 → net 70,40
--     oF2 teslim_edildi teslimde 160 (adet 2) oran 0 → net 160
--     oF3 gelmedi online alindi  80  oran 0,12 → net 70,40
--     oF4 odendi online alindi   80  oran 0,12 (türetilmiş gelmedi) → 70,40
--     oF5 odendi teslimde bekliyor (türetilmiş gelmedi; sayılmaz)
--     oF6 iptal_musteri iade_edildi (sayılmaz)
--     oF7 iptal_isletme alindi, iadesi bekliyor (sayılmaz)
--     oF8 gelmedi teslimde bekliyor (sayılmaz)
--   Nisan 2026 (bagFnisan): oF9 teslim_edildi online 80 oran 0,12
--   Mart beklenen: teslim 2 sipariş / 3 paket / brüt 240 / net 230,40;
--   gelmedi 2 / 2 / 160 / 140,80; toplam brüt 400, komisyon 28,80, net 371,20.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('adm',       'a3000000-0000-4000-8000-000000000000'),
  ('u1',        'a3000000-0000-4000-8000-000000000001'),
  ('u2',        'a3000000-0000-4000-8000-000000000002'),
  ('u3',        'a3000000-0000-4000-8000-000000000003'),
  ('u4',        'a3000000-0000-4000-8000-000000000004'),
  ('u5',        'a3000000-0000-4000-8000-000000000005'),
  ('u6',        'a3000000-0000-4000-8000-000000000006'),
  ('bizA',      'b3000000-0000-4000-8000-00000000000a'),
  ('bizF',      'b3000000-0000-4000-8000-00000000000f'),
  ('bizP',      'b3000000-0000-4000-8000-0000000000b0'),
  ('bagA1',     'c3000000-0000-4000-8000-0000000000a1'),
  ('bagA2',     'c3000000-0000-4000-8000-0000000000a2'),
  ('bagAeski',  'c3000000-0000-4000-8000-0000000000a3'),
  ('bagAdun',   'c3000000-0000-4000-8000-0000000000a4'),
  ('bagAgec',   'c3000000-0000-4000-8000-0000000000a5'),
  ('bagF1',     'c3000000-0000-4000-8000-0000000000f1'),
  ('bagFmart',  'c3000000-0000-4000-8000-0000000000f2'),
  ('bagFnisan', 'c3000000-0000-4000-8000-0000000000f3'),
  ('bagP1',     'c3000000-0000-4000-8000-0000000000b1'),
  ('oA1',       'd3000000-0000-4000-8000-0000000000a1'),
  ('oA2',       'd3000000-0000-4000-8000-0000000000a2'),
  ('oA3',       'd3000000-0000-4000-8000-0000000000a3'),
  ('oA4',       'd3000000-0000-4000-8000-0000000000a4'),
  ('oG1',       'd3000000-0000-4000-8000-0000000000b1'),
  ('oG2',       'd3000000-0000-4000-8000-0000000000b2'),
  ('oD1',       'd3000000-0000-4000-8000-0000000000c1'),
  ('oE1',       'd3000000-0000-4000-8000-0000000000e1'),
  ('oFx',       'd3000000-0000-4000-8000-0000000000f0'),
  ('oF1',       'd3000000-0000-4000-8000-0000000000f1'),
  ('oF2',       'd3000000-0000-4000-8000-0000000000f2'),
  ('oF3',       'd3000000-0000-4000-8000-0000000000f3'),
  ('oF4',       'd3000000-0000-4000-8000-0000000000f4'),
  ('oF5',       'd3000000-0000-4000-8000-0000000000f5'),
  ('oF6',       'd3000000-0000-4000-8000-0000000000f6'),
  ('oF7',       'd3000000-0000-4000-8000-0000000000f7'),
  ('oF8',       'd3000000-0000-4000-8000-0000000000f8'),
  ('oF9',       'd3000000-0000-4000-8000-0000000000f9');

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
-- Test verisi (postgres rolüyle; RLS ve paket kuralları uygulanmaz)
-- ---------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  (pg_temp.id('adm'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-adm@example.invalid', '{}', '{"ad":"Admin"}', now(), now()),
  (pg_temp.id('u1'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u1@example.invalid', '{}', '{"ad":"Sahip Bir"}', now(), now()),
  (pg_temp.id('u2'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u2@example.invalid', '{}', '{"ad":"Çalışan İki"}', now(), now()),
  (pg_temp.id('u3'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u3@example.invalid', '{}', '{"ad":"Deniz Kaya"}', now(), now()),
  (pg_temp.id('u4'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u4@example.invalid', '{}', '{"ad":"Ece"}', now(), now()),
  (pg_temp.id('u5'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u5@example.invalid', '{}', '{"ad":"Sahip Beş"}', now(), now()),
  (pg_temp.id('u6'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'biz-u6@example.invalid', '{}', '{"ad":"Yeni Sahip"}', now(), now());

update public.users set is_admin = true where id = pg_temp.id('adm');

insert into public.businesses (id, ad, adres, konum, kategori, durum,
                               commission_rate, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'Moda Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9857)'),
   'firin', 'onaylandi', 0.15, now(), now() + interval '1 month'),
  (pg_temp.id('bizF'), 'Fenerbahçe Fırın', 'Fenerbahçe, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0350 40.9700)'),
   'firin', 'onaylandi', 0.12, now() - interval '400 days', now() - interval '370 days'),
  (pg_temp.id('bizP'), 'Bekleyen Pastane', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9875)'),
   'pastane', 'beklemede', 0.15, null, null);

insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
values
  (pg_temp.id('bizA'), 'Sahip Bir', '1234567890',  'TR330006100519786457841326'),
  (pg_temp.id('bizF'), 'Sahip Beş', '12345678901', 'TR330006100519786457841326'),
  (pg_temp.id('bizP'), 'Sahip Beş', '12345678901', 'TR330006100519786457841326');

insert into public.business_members (user_id, business_id, rol)
values (pg_temp.id('u1'), pg_temp.id('bizA'), 'sahip'),
       (pg_temp.id('u2'), pg_temp.id('bizA'), 'calisan'),
       (pg_temp.id('u5'), pg_temp.id('bizF'), 'sahip'),
       (pg_temp.id('u5'), pg_temp.id('bizP'), 'sahip');

-- g0 = bugünün 00:00'ı (İstanbul); s = bugün başlamış bir an; gs = gün sonu.
with t as (
  select g.g0,
         greatest(now() - interval '1 hour', g.g0)  as s,
         greatest(now() - interval '3 hours', g.g0) as es,
         g.g0 + interval '1 day' - interval '1 second' as gs
  from (
    select date_trunc('day', now() at time zone 'Europe/Istanbul')
             at time zone 'Europe/Istanbul' as g0
  ) g
)
insert into public.bags (id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis)
select v.id, v.biz, v.baslik, '', v.normal, v.satis, v.adet, v.bas, v.bit
from t, lateral (values
  (pg_temp.id('bagA1'), pg_temp.id('bizA'), 'Ekmek paketi', 150::numeric, 60::numeric, 5,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagA2'), pg_temp.id('bizA'), 'Tatlı paketi', 120, 45, 3,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagAeski'), pg_temp.id('bizA'), 'Öğle paketi', 120, 50, 4,
   t.es, now() - interval '1 minute'),
  (pg_temp.id('bagAdun'), pg_temp.id('bizA'), 'Dünkü paket', 120, 50, 2,
   now() - interval '1 day', now() - interval '1 day' + interval '1 hour'),
  (pg_temp.id('bagAgec'), pg_temp.id('bizA'), 'Gece paketi', 100, 40, 2,
   now() + (t.gs - now()) / 2, t.gs),
  (pg_temp.id('bagF1'), pg_temp.id('bizF'), 'Fırın paketi', 200, 80, 3,
   t.s, now() + interval '3 hours'),
  (pg_temp.id('bagFmart'), pg_temp.id('bizF'), 'Mart paketi', 200, 80, 20,
   timestamptz '2026-03-10 19:00:00+03', timestamptz '2026-03-10 20:00:00+03'),
  (pg_temp.id('bagFnisan'), pg_temp.id('bizF'), 'Nisan paketi', 200, 80, 20,
   timestamptz '2026-04-02 19:00:00+03', timestamptz '2026-04-02 20:00:00+03'),
  (pg_temp.id('bagP1'), pg_temp.id('bizP'), 'Bekleyen paket', 100, 40, 2,
   t.s, now() + interval '3 hours')
) as v(id, biz, baslik, normal, satis, adet, bas, bit);

insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           odeme_id, tutar, commission_rate, adet, teslim_zamani)
values
  (pg_temp.id('oA1'), pg_temp.id('bagA1'),    pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-a1', 60,  0, 1, null),
  (pg_temp.id('oA2'), pg_temp.id('bagA1'),    pg_temp.id('u4'), 'odendi',        'teslimde', 'bekliyor',    null,     120, 0, 2, null),
  (pg_temp.id('oA3'), pg_temp.id('bagA1'),    pg_temp.id('u3'), 'teslim_edildi', 'online',   'alindi',      'pay-a3', 60,  0, 1, now() - interval '10 minutes'),
  (pg_temp.id('oA4'), pg_temp.id('bagA1'),    pg_temp.id('u4'), 'iptal_musteri', 'online',   'iade_edildi', 'pay-a4', 60,  0, 1, null),
  (pg_temp.id('oG1'), pg_temp.id('bagAeski'), pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-g1', 50,  0, 1, null),
  (pg_temp.id('oG2'), pg_temp.id('bagAeski'), pg_temp.id('u4'), 'odendi',        'teslimde', 'bekliyor',    null,     50,  0, 1, null),
  (pg_temp.id('oD1'), pg_temp.id('bagAdun'),  pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-d1', 50,  0, 1, null),
  (pg_temp.id('oE1'), pg_temp.id('bagAgec'),  pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-e1', 40,  0, 1, null),
  (pg_temp.id('oFx'), pg_temp.id('bagF1'),    pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-fx', 80,  0.12, 1, null),
  (pg_temp.id('oF1'), pg_temp.id('bagFmart'), pg_temp.id('u3'), 'teslim_edildi', 'online',   'alindi',      'pay-f1', 80,  0.12, 1, timestamptz '2026-03-10 19:10:00+03'),
  (pg_temp.id('oF2'), pg_temp.id('bagFmart'), pg_temp.id('u4'), 'teslim_edildi', 'teslimde', 'alindi',      null,     160, 0,    2, timestamptz '2026-03-10 19:20:00+03'),
  (pg_temp.id('oF3'), pg_temp.id('bagFmart'), pg_temp.id('u3'), 'gelmedi',       'online',   'alindi',      'pay-f3', 80,  0.12, 1, null),
  (pg_temp.id('oF4'), pg_temp.id('bagFmart'), pg_temp.id('u4'), 'odendi',        'online',   'alindi',      'pay-f4', 80,  0.12, 1, null),
  (pg_temp.id('oF5'), pg_temp.id('bagFmart'), pg_temp.id('u3'), 'odendi',        'teslimde', 'bekliyor',    null,     80,  0.12, 1, null),
  (pg_temp.id('oF6'), pg_temp.id('bagFmart'), pg_temp.id('u4'), 'iptal_musteri', 'online',   'iade_edildi', 'pay-f6', 80,  0.12, 1, null),
  (pg_temp.id('oF7'), pg_temp.id('bagFmart'), pg_temp.id('u3'), 'iptal_isletme', 'online',   'alindi',      'pay-f7', 80,  0.12, 1, null),
  (pg_temp.id('oF8'), pg_temp.id('bagFmart'), pg_temp.id('u4'), 'gelmedi',       'teslimde', 'bekliyor',    null,     80,  0.12, 1, null),
  (pg_temp.id('oF9'), pg_temp.id('bagFnisan'), pg_temp.id('u3'), 'teslim_edildi', 'online',  'alindi',      'pay-f9', 80,  0.12, 1, timestamptz '2026-04-02 19:10:00+03');

insert into public.order_pickup_codes (order_id, teslim_kodu)
values (pg_temp.id('oA1'), '111111'), (pg_temp.id('oA2'), '222222'),
       (pg_temp.id('oA3'), '333333'), (pg_temp.id('oA4'), '444444'),
       (pg_temp.id('oG1'), '555555'), (pg_temp.id('oG2'), '666666'),
       (pg_temp.id('oD1'), '777777'), (pg_temp.id('oE1'), '888888'),
       (pg_temp.id('oFx'), '999999');

-- Satılanlar (insert trigger kalan_adet'i adet'e eşitledi).
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagA1');    -- 5 − (1 + 2 + 1)
update public.bags set kalan_adet = 2 where id = pg_temp.id('bagAeski'); -- 4 − 2
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagAdun');  -- 2 − 1
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagAgec');  -- 2 − 1
update public.bags set kalan_adet = 2 where id = pg_temp.id('bagF1');    -- 3 − 1

-- Takipçiler: bizA'da bildirimi açık 2 (u3, u6), kapalı 1 (u4).
insert into public.favorites (user_id, business_id, bildirim)
values (pg_temp.id('u3'), pg_temp.id('bizA'), true),
       (pg_temp.id('u4'), pg_temp.id('bizA'), false),
       (pg_temp.id('u6'), pg_temp.id('bizA'), true),
       (pg_temp.id('u3'), pg_temp.id('bizF'), true);

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
declare
  -- İşletmeye dönen hiçbir satırda yer almaması gereken sütun adları.
  c_gizli constant text := $g$array['teslim_kodu', 'kod', 'user_id', 'telefon', 'email',
                                    'commission_rate', 'odeme_id', 'free_until']$g$;
  c_fonk  constant text := $g$array['apply_business', 'approve_business', 'reject_business',
                                    'my_businesses', 'business_orders', 'business_earnings',
                                    'business_follower_count', 'add_bag_quantity',
                                    'verify_pickup']$g$;
  -- Geçerli başvuru (IBAN boşluklu ve küçük harfli: sunucu normalize eder).
  c_basvuru constant text := $g$select public.apply_business(
       '  Yeni Kafe ', 'kafe', 'Yeldeğirmeni, Kadıköy', 40.99, 29.03,
       'Yeni Sahip', '1234567890', 'tr33 0006 1005 1978 6457 8413 26')$g$;
  c_yanlis_a1  constant text := $g$u2: select public.verify_pickup({bizA}, '000000', {oA1})$g$;
  c_yanlis_kod constant text := $g$u2: select public.verify_pickup({bizA}, '000000')$g$;
  c_aralik constant text := $g$now() - interval '2 days', now() + interval '2 days'$g$;
begin
  -- ===== yetkiler =====
  perform pg_temp.expect_count('yetki: PUBLIC''te işletme fonksiyonlarının EXECUTE''u yok', 'postgres',
    format($q$select count(*) from pg_proc p, aclexplode(p.proacl) a
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and a.grantee = 0$q$, c_fonk), 0);
  perform pg_temp.expect_count('yetki: anon hiçbirini çalıştıramaz', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and has_function_privilege('anon', p.oid, 'execute')$q$, c_fonk), 0);
  perform pg_temp.expect_count('yetki: authenticated dokuzunu da çalıştırır', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and has_function_privilege('authenticated', p.oid, 'execute')$q$, c_fonk), 9);
  perform pg_temp.expect_count('yetki: dokuzu da security definer ve search_path boş', 'postgres',
    format($q$select count(*) from pg_proc p
       where p.proname = any (%s) and p.pronamespace = 'public'::regnamespace
         and p.prosecdef and 'search_path=""' = any (p.proconfig)$q$, c_fonk), 9);
  perform pg_temp.expect_count('yetki: private çekirdek ve yardımcılar istemciye kapalı', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname in ('approve_business_core', 'reject_business_core',
                           'require_member', 'kisa_ad', 'iban_gecerli')
         and (has_function_privilege('authenticated', p.oid, 'execute')
              or has_function_privilege('anon', p.oid, 'execute'))$q$, 0);
  perform pg_temp.expect_count('yetki: beş private fonksiyon da var', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname in ('approve_business_core', 'reject_business_core',
                           'require_member', 'kisa_ad', 'iban_gecerli')$q$, 5);
  perform pg_temp.expect_error('yetki: sahip çekirdeği doğrudan çağıramaz', 'u1',
    $q$select private.approve_business_core({bizP})$q$, '42501');
  perform pg_temp.expect_count('yetki: pickup_attempts RLS açık, istemciye yetki yok', 'postgres',
    $q$select (c.relrowsecurity
            and not has_table_privilege('authenticated', c.oid, 'SELECT')
            and not has_table_privilege('authenticated', c.oid, 'INSERT')
            and not has_table_privilege('anon', c.oid, 'SELECT'))::int
       from pg_class c where c.oid = 'public.pickup_attempts'::regclass$q$, 1);
  perform pg_temp.expect_error('yetki: üye pickup_attempts''i okuyamaz', 'u1',
    $q$select count(*) from public.pickup_attempts$q$, '42501');
  perform pg_temp.expect_error('yetki: anon apply_business çağıramaz', 'anon', c_basvuru, '42501');
  perform pg_temp.expect_error('yetki: anon verify_pickup çağıramaz', 'anon',
    $q$select public.verify_pickup({bizA}, '111111', {oA1})$q$, '42501');
  perform pg_temp.expect_error('yetki: anon my_businesses çağıramaz', 'anon',
    $q$select count(*) from public.my_businesses()$q$, '42501');
  perform pg_temp.expect_error('oturum: sub''suz apply_business → GB001', 'nosub', c_basvuru, 'GB001');
  perform pg_temp.expect_error('oturum: sub''suz my_businesses → GB001', 'nosub',
    $q$select count(*) from public.my_businesses()$q$, 'GB001');
  perform pg_temp.expect_error('oturum: sub''suz verify_pickup → GB001', 'nosub',
    $q$select public.verify_pickup({bizA}, '111111', {oA1})$q$, 'GB001');
  perform pg_temp.expect_error('oturum: sub''suz approve_business → GB001', 'nosub',
    $q$select public.approve_business({bizP})$q$, 'GB001');

  -- ===== yardımcılar =====
  perform pg_temp.expect_count('kısa ad: "Deniz Kaya" → "Deniz K."', 'postgres',
    $q$select (private.kisa_ad('Deniz Kaya') = 'Deniz K.')::int$q$, 1);
  perform pg_temp.expect_count('kısa ad: üç kelime → ilk ad + son kelimenin baş harfi', 'postgres',
    $q$select (private.kisa_ad('  Deniz   Can  Öztürk ') = 'Deniz Ö.')::int$q$, 1);
  perform pg_temp.expect_count('kısa ad: tek kelime aynen, boş/null → null', 'postgres',
    $q$select (private.kisa_ad('Ece') = 'Ece' and private.kisa_ad('  ') is null
               and private.kisa_ad(null) is null)::int$q$, 1);
  perform pg_temp.expect_count('iban: geçerli / tek rakam hatalı / biçim bozuk', 'postgres',
    $q$select (private.iban_gecerli('TR330006100519786457841326')
               and not private.iban_gecerli('TR330006100519786457841327')
               and not private.iban_gecerli('TR33000610051978645784132')
               and not private.iban_gecerli('DE330006100519786457841326'))::int$q$, 1);

  -- ===== başvuru =====
  perform pg_temp.expect_seq_count('başvuru: beklemede işletme + private + sahip üyeliği oluşur', array[
    'u6:' || c_basvuru,
    $q$postgres: select count(*) from public.businesses b
       join public.business_private bp on bp.business_id = b.id
       join public.business_members m on m.business_id = b.id
       where m.user_id = {u6} and m.rol = 'sahip' and b.durum = 'beklemede'
         and b.ad = 'Yeni Kafe' and b.kategori = 'kafe' and b.onay_zamani is null
         and b.free_until is null and bp.yetkili_ad = 'Yeni Sahip'
         and bp.vergi_no = '1234567890' and bp.iban = 'TR330006100519786457841326'$q$], 1);
  perform pg_temp.expect_seq_count('başvuru: konum doğru yazılır (lat/lng)', array[
    'u6:' || c_basvuru,
    $q$u6: select count(*) from public.my_businesses()
       where abs(lat - 40.99) < 1e-6 and abs(lng - 29.03) < 1e-6$q$], 1);
  perform pg_temp.expect_seq_count('başvuru: dönüş değeri işletmenin id''si; sahibi my_businesses''ta görür', array[
    $q$u6: select set_config('test.son', ($q$ || substr(c_basvuru, 8) || $q$)::text, true)$q$,
    $q$u6: select count(*) from public.my_businesses(current_setting('test.son')::uuid)
       where durum = 'beklemede' and rol = 'sahip' and iban = 'TR330006100519786457841326'$q$], 1);
  perform pg_temp.expect_seq_error('başvuru: ikinci bekleyen başvuru → GB006 bekleyen', array[
    'u6:' || c_basvuru, 'u6:' || c_basvuru], 'GB006', '{"neden": "bekleyen"}');
  perform pg_temp.expect_error('başvuru: bekleyen işletmesi (bizP) olan u5 → GB006', 'u5',
    c_basvuru, 'GB006', '{"neden": "bekleyen"}');
  perform pg_temp.expect_seq_count('başvuru: reddedilince yeniden başvurulabilir', array[
    $q$u6: select set_config('test.son', ($q$ || substr(c_basvuru, 8) || $q$)::text, true)$q$,
    $q$postgres: select private.reject_business_core(current_setting('test.son')::uuid)$q$,
    'u6:' || c_basvuru,
    $q$postgres: select count(*) from public.business_members where user_id = {u6}$q$], 2);
  perform pg_temp.expect_seq_error('başvuru: 24 saatte 4. başvuru → GB006 sinir', array[
    'u6:' || c_basvuru,
    $q$postgres: update public.businesses b set durum = 'reddedildi'
       from public.business_members m where m.business_id = b.id and m.user_id = {u6}$q$,
    'u6:' || c_basvuru,
    $q$postgres: update public.businesses b set durum = 'reddedildi'
       from public.business_members m where m.business_id = b.id and m.user_id = {u6}$q$,
    'u6:' || c_basvuru,
    $q$postgres: update public.businesses b set durum = 'reddedildi'
       from public.business_members m where m.business_id = b.id and m.user_id = {u6}$q$,
    'u6:' || c_basvuru], 'GB006', '{"neden": "sinir"}');
  perform pg_temp.expect_error('başvuru: IBAN sağlaması yanlış → GB005 iban', 'u6',
    $q$select public.apply_business('Kafe', 'kafe', 'Adres', 40.99, 29.03, 'Yetkili',
         '1234567890', 'TR330006100519786457841327')$q$, 'GB005', '{"alan": "iban"}');
  perform pg_temp.expect_error('başvuru: vergi no 9 hane → GB005 vergi_no', 'u6',
    $q$select public.apply_business('Kafe', 'kafe', 'Adres', 40.99, 29.03, 'Yetkili',
         '123456789', 'TR330006100519786457841326')$q$, 'GB005', '{"alan": "vergi_no"}');
  perform pg_temp.expect_error('başvuru: ad boş → GB005 ad', 'u6',
    $q$select public.apply_business('   ', 'kafe', 'Adres', 40.99, 29.03, 'Yetkili',
         '1234567890', 'TR330006100519786457841326')$q$, 'GB005', '{"alan": "ad"}');
  perform pg_temp.expect_error('başvuru: enlem aralık dışı → GB005 konum', 'u6',
    $q$select public.apply_business('Kafe', 'kafe', 'Adres', 95, 29.03, 'Yetkili',
         '1234567890', 'TR330006100519786457841326')$q$, 'GB005', '{"alan": "konum"}');
  perform pg_temp.expect_error('başvuru: yetkili adı boş → GB005 yetkili_ad', 'u6',
    $q$select public.apply_business('Kafe', 'kafe', 'Adres', 40.99, 29.03, '',
         '1234567890', 'TR330006100519786457841326')$q$, 'GB005', '{"alan": "yetkili_ad"}');
  perform pg_temp.expect_seq_error('başvuru: beklemedeki işletme paket açamaz (RLS)', array[
    $q$u6: select set_config('test.son', ($q$ || substr(c_basvuru, 8) || $q$)::text, true)$q$,
    $q$u6: insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                   teslim_baslangic, teslim_bitis)
       values (current_setting('test.son')::uuid, 'x', 100, 40, 1, now(), now() + interval '1 hour')$q$],
    '42501');

  -- ===== onay / ret =====
  perform pg_temp.expect_error('onay: sahip (admin değil) onaylayamaz → GB004', 'u5',
    $q$select public.approve_business({bizP})$q$, 'GB004');
  perform pg_temp.expect_error('onay: başka sahip onaylayamaz → GB004', 'u1',
    $q$select public.approve_business({bizP})$q$, 'GB004');
  perform pg_temp.expect_error('ret: admin olmayan reddedemez → GB004', 'u1',
    $q$select public.reject_business({bizP})$q$, 'GB004');
  perform pg_temp.expect_seq_count('onay: admin onaylar; onay_zamani = şimdi, free_until = +1 ay, oran şemadaki', array[
    $q$adm: select public.approve_business({bizP})$q$,
    $q$postgres: select count(*) from public.businesses
       where id = {bizP} and durum = 'onaylandi' and onay_zamani = now()
         and free_until = ((now() at time zone 'Europe/Istanbul') + interval '1 month')
                            at time zone 'Europe/Istanbul'
         and commission_rate = 0.15$q$], 1);
  perform pg_temp.expect_seq_count('onay: komisyon oranı verilebilir (0,10)', array[
    $q$adm: select public.approve_business({bizP}, 0.10)$q$,
    $q$postgres: select count(*) from public.businesses
       where id = {bizP} and durum = 'onaylandi' and commission_rate = 0.1000$q$], 1);
  perform pg_temp.expect_error('onay: oran 1,5 → 22023', 'adm',
    $q$select public.approve_business({bizP}, 1.5)$q$, '22023');
  perform pg_temp.expect_seq_error('onay: ikinci onay → GB007 (ücretsiz dönem sıfırlanmaz)', array[
    $q$adm: select public.approve_business({bizP})$q$,
    $q$adm: select public.approve_business({bizP})$q$], 'GB007');
  perform pg_temp.expect_error('onay: zaten onaylı işletme → GB007', 'adm',
    $q$select public.approve_business({bizA})$q$, 'GB007');
  perform pg_temp.expect_error('onay: olmayan işletme → GB002', 'adm',
    $q$select public.approve_business(gen_random_uuid())$q$, 'GB002');
  perform pg_temp.expect_seq_count('onay: sahibi my_businesses''ta onaylı ve ücretsiz dönemi görür', array[
    $q$adm: select public.approve_business({bizP})$q$,
    $q$u5: select count(*) from public.my_businesses({bizP})
       where durum = 'onaylandi' and free_until > now() and onay_zamani = now()
         and commission_rate = 0.15$q$], 1);
  perform pg_temp.expect_seq_count('onay: onaydan sonra sahibi paket açabilir', array[
    $q$adm: select public.approve_business({bizP})$q$,
    $q$u5: with i as (insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati,
                                              adet, teslim_baslangic, teslim_bitis)
                     values ({bizP}, 'İlk paket', 100, 40, 3, now(), now() + interval '1 hour')
                     returning kalan_adet)
       select kalan_adet from i$q$], 3);
  perform pg_temp.expect_seq_count('onay: SQL Editor yolu (postgres → çekirdek) aynı sonucu verir', array[
    $q$postgres: select private.approve_business_core({bizP}, 0.2)$q$,
    $q$postgres: select count(*) from public.businesses
       where id = {bizP} and durum = 'onaylandi' and onay_zamani = now()
         and free_until > now() + interval '27 days' and commission_rate = 0.2$q$], 1);
  perform pg_temp.expect_seq_count('ret: admin reddeder; onay alanları boş kalır', array[
    $q$adm: select public.reject_business({bizP})$q$,
    $q$postgres: select count(*) from public.businesses
       where id = {bizP} and durum = 'reddedildi' and onay_zamani is null and free_until is null$q$], 1);
  perform pg_temp.expect_error('ret: onaylı işletme reddedilemez → GB007', 'adm',
    $q$select public.reject_business({bizA})$q$, 'GB007');
  perform pg_temp.expect_seq_error('ret: ikinci ret → GB007', array[
    $q$adm: select public.reject_business({bizP})$q$,
    $q$adm: select public.reject_business({bizP})$q$], 'GB007');
  perform pg_temp.expect_seq_count('ret: reddedilen sonradan onaylanabilir', array[
    $q$adm: select public.reject_business({bizP})$q$,
    $q$adm: select public.approve_business({bizP})$q$,
    $q$postgres: select count(*) from public.businesses
       where id = {bizP} and durum = 'onaylandi' and free_until is not null$q$], 1);

  -- ===== my_businesses =====
  perform pg_temp.expect_count('işletmelerim: sahip tüm alanları görür', 'u1',
    $q$select count(*) from public.my_businesses()
       where id = {bizA} and rol = 'sahip' and durum = 'onaylandi' and ad = 'Moda Fırını'
         and commission_rate = 0.15 and free_until > now() and onay_zamani is not null
         and yetkili_ad = 'Sahip Bir' and vergi_no = '1234567890'
         and iban = 'TR330006100519786457841326'
         and abs(lat - 40.9857) < 1e-6 and abs(lng - 29.0250) < 1e-6$q$, 1);
  perform pg_temp.expect_count('işletmelerim: sahip yalnızca kendi işletmesini görür (1 satır)', 'u1',
    $q$select count(*) from public.my_businesses()$q$, 1);
  perform pg_temp.expect_count('işletmelerim: çalışan işletmeyi ve rolünü görür', 'u2',
    $q$select count(*) from public.my_businesses()
       where id = {bizA} and rol = 'calisan' and ad = 'Moda Fırını'$q$, 1);
  perform pg_temp.expect_count('işletmelerim: çalışanda sahip bilgileri null', 'u2',
    $q$select count(*) from public.my_businesses()
       where commission_rate is null and free_until is null and onay_zamani is null
         and yetkili_ad is null and vergi_no is null and iban is null$q$, 1);
  perform pg_temp.expect_count('işletmelerim: çalışan business_private''ı tablodan da okuyamaz', 'u2',
    $q$select count(*) from public.business_private where business_id = {bizA}$q$, 0);
  perform pg_temp.expect_count('işletmelerim: beklemedeki işletme de döner (u5: F + P)', 'u5',
    $q$select count(*) from public.my_businesses()
       where (id = {bizF} and durum = 'onaylandi') or (id = {bizP} and durum = 'beklemede')$q$, 2);
  perform pg_temp.expect_count('işletmelerim: müşteri (üye değil) boş', 'u3',
    $q$select count(*) from public.my_businesses()$q$, 0);
  perform pg_temp.expect_count('işletmelerim: üye olmadığı id ile boş', 'u5',
    $q$select count(*) from public.my_businesses({bizA})$q$, 0);
  perform pg_temp.expect_count('işletmelerim: tam 17 sütun', 'u1',
    $q$select count(*) from jsonb_object_keys(
         (select to_jsonb(n) from public.my_businesses() n limit 1))$q$, 17);

  -- ===== üye olmayan hiçbir işletme verisini göremez =====
  perform pg_temp.expect_error('üye değil: başka sahip business_orders → GB002', 'u5',
    format($q$select count(*) from public.business_orders({bizA}, %s)$q$, c_aralik), 'GB002');
  perform pg_temp.expect_error('üye değil: müşteri business_orders → GB002', 'u3',
    format($q$select count(*) from public.business_orders({bizA}, %s)$q$, c_aralik), 'GB002');
  perform pg_temp.expect_error('üye değil: business_earnings → GB002', 'u5',
    $q$select public.business_earnings({bizA})$q$, 'GB002');
  perform pg_temp.expect_error('üye değil: business_follower_count → GB002', 'u5',
    $q$select public.business_follower_count({bizA})$q$, 'GB002');
  perform pg_temp.expect_error('üye değil: verify_pickup → GB002', 'u5',
    $q$select public.verify_pickup({bizA}, '111111', {oA1})$q$, 'GB002');
  perform pg_temp.expect_error('üye değil: add_bag_quantity → GB002', 'u5',
    $q$select public.add_bag_quantity({bagA1}, 1)$q$, 'GB002');
  perform pg_temp.expect_error('üye değil: olmayan işletme de GB002', 'u1',
    $q$select public.business_follower_count(gen_random_uuid())$q$, 'GB002');

  -- ===== business_orders =====
  perform pg_temp.expect_count('siparişler: çalışan işletmenin 8 siparişini görür', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)$q$, c_aralik), 8);
  perform pg_temp.expect_count('siparişler: başka işletmenin siparişi (oFx) yok', 'u1',
    format($q$select count(*) from public.business_orders({bizA}, %s) where id = {oFx}$q$,
           c_aralik), 0);
  perform pg_temp.expect_count('siparişler: müşteri adı kısa ("Deniz K.")', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)
       where id = {oA1} and musteri_ad = 'Deniz K.'$q$, c_aralik), 1);
  perform pg_temp.expect_count('siparişler: tek kelimelik ad aynen ("Ece")', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)
       where id = {oA2} and musteri_ad = 'Ece'$q$, c_aralik), 1);
  perform pg_temp.expect_count('siparişler: hiçbir satırda tam ad yok', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s) n
       where to_jsonb(n)::text like '%%Kaya%%'$q$, c_aralik), 0);
  perform pg_temp.expect_count('siparişler: hiçbir satırda teslim kodu değeri yok', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s) n
       where to_jsonb(n)::text ~ '"(111111|222222|333333|444444|555555|666666|777777|888888)"'$q$,
           c_aralik), 0);
  perform pg_temp.expect_count('siparişler: yasak sütun adı yok', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s) n,
         jsonb_object_keys(to_jsonb(n)) k where k = any (%s)$q$, c_aralik, c_gizli), 0);
  perform pg_temp.expect_count('siparişler: tam 16 sütun', 'u2',
    format($q$select count(*) from jsonb_object_keys(
         (select to_jsonb(n) from public.business_orders({bizA}, %s) n limit 1))$q$, c_aralik), 16);
  perform pg_temp.expect_count('siparişler: katalog — dönüş tiplerinde yasak ad yok', 'postgres',
    format($q$select count(*) from pg_attribute a
       where a.attrelid in (
               select typrelid from pg_type
               where oid in ('public.business_order_listing'::regtype,
                             'public.pickup_result'::regtype))
         and a.attnum > 0 and not a.attisdropped
         and a.attname = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('siparişler: içerik (paket, adet, tutar, birim fiyat, ödeme)', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)
       where id = {oA2} and bag_id = {bagA1} and baslik = 'Ekmek paketi' and adet = 2
         and tutar = 120.00 and birim_fiyat = 60.00 and odeme_yontemi = 'teslimde'
         and odeme_durumu = 'bekliyor' and durum = 'odendi' and gorunen_durum = 'odendi'
         and teslim_bitis > teslim_baslangic$q$, c_aralik), 1);
  perform pg_temp.expect_count('siparişler: bitişi geçmiş odendi → gorunen_durum gelmedi', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)
       where id in ({oG1}, {oG2}, {oD1}) and durum = 'odendi' and gorunen_durum = 'gelmedi'$q$,
           c_aralik), 3);
  perform pg_temp.expect_count('siparişler: teslim edilen ve iptal de döner', 'u2',
    format($q$select count(*) from public.business_orders({bizA}, %s)
       where (id = {oA3} and durum = 'teslim_edildi' and teslim_zamani is not null)
          or (id = {oA4} and durum = 'iptal_musteri')$q$, c_aralik), 2);
  perform pg_temp.expect_count('siparişler: aralık teslim başlangıcına göre (yalnızca Mart)', 'u5',
    $q$select count(*) from public.business_orders({bizF},
         timestamptz '2026-03-01 00:00+03', timestamptz '2026-04-01 00:00+03')$q$, 8);
  perform pg_temp.expect_seq_count('siparişler: hesabı silinmiş müşteri → ad null', array[
    $q$postgres: update public.orders set user_id = null where id = {oA1}$q$,
    format($q$u2: select count(*) from public.business_orders({bizA}, %s)
       where id = {oA1} and musteri_ad is null$q$, c_aralik)], 1);
  perform pg_temp.expect_error('siparişler: 92 günden uzun aralık → 22023', 'u2',
    $q$select count(*) from public.business_orders({bizA}, now() - interval '100 days', now())$q$,
    '22023');
  perform pg_temp.expect_error('siparişler: ters aralık → 22023', 'u2',
    $q$select count(*) from public.business_orders({bizA}, now(), now() - interval '1 day')$q$,
    '22023');
  perform pg_temp.expect_count('siparişler: kontrol — üye teslim kodunu tablodan da okuyamaz', 'u1',
    $q$select count(*) from public.order_pickup_codes$q$, 0);

  -- ===== business_earnings =====
  perform pg_temp.expect_error('kazanç: çalışan göremez → GB003', 'u2',
    $q$select public.business_earnings({bizA})$q$, 'GB003');
  perform pg_temp.expect_count('kazanç: Mart teslim edilenler (2 sipariş, 3 paket, 240 → 230,40)', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2026-03-15') e
       where e.ay = date '2026-03-01' and e.teslim_siparis_sayisi = 2
         and e.teslim_paket_adedi = 3 and e.teslim_brut = 240.00 and e.teslim_net = 230.40$q$, 1);
  perform pg_temp.expect_count('kazanç: Mart gelmedi — online alindi (yazılmış + türetilmiş): 2 / 160 → 140,80', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2026-03-15') e
       where e.gelmedi_siparis_sayisi = 2 and e.gelmedi_paket_adedi = 2
         and e.gelmedi_brut = 160.00 and e.gelmedi_net = 140.80$q$, 1);
  perform pg_temp.expect_count('kazanç: Mart toplam brüt 400, komisyon 28,80, net 371,20', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2026-03-01') e
       where e.brut_tutar = 400.00 and e.komisyon_tutar = 28.80 and e.net_kazanc = 371.20$q$, 1);
  perform pg_temp.expect_seq_count('kazanç: teslimde ödemeli gelmedi ve iptaller sayılmaz (silince aynı)', array[
    $q$postgres: delete from public.orders where id in ({oF5}, {oF6}, {oF7}, {oF8})$q$,
    $q$u5: select count(*) from public.business_earnings({bizF}, '2026-03-01') e
       where e.brut_tutar = 400.00 and e.net_kazanc = 371.20$q$], 1);
  perform pg_temp.expect_seq_count('kazanç: türetilmiş gelmedi tabloya yazılınca sonuç aynı', array[
    $q$postgres: update public.orders set durum = 'gelmedi' where id = {oF4}$q$,
    $q$u5: select count(*) from public.business_earnings({bizF}, '2026-03-01') e
       where e.gelmedi_siparis_sayisi = 2 and e.gelmedi_net = 140.80$q$], 1);
  perform pg_temp.expect_seq_count('kazanç: iade edilen iptal sayılmaz (gelmedi → iptal + iade)', array[
    $q$postgres: update public.orders set durum = 'iptal_isletme', odeme_durumu = 'iade_edildi'
       where id = {oF3}$q$,
    $q$u5: select count(*) from public.business_earnings({bizF}, '2026-03-01') e
       where e.gelmedi_siparis_sayisi = 1 and e.gelmedi_net = 70.40 and e.net_kazanc = 300.80$q$], 1);
  perform pg_temp.expect_count('kazanç: ücretsiz dönemde verilen sipariş (oran 0) kesintisiz', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2026-03-01') e
       where e.teslim_brut - e.teslim_net = 9.60$q$, 1);
  perform pg_temp.expect_count('kazanç: ay sınırı — Nisan yalnızca oF9 (80 → 70,40)', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2026-04-30') e
       where e.ay = date '2026-04-01' and e.teslim_siparis_sayisi = 1 and e.teslim_net = 70.40
         and e.gelmedi_siparis_sayisi = 0 and e.net_kazanc = 70.40$q$, 1);
  perform pg_temp.expect_count('kazanç: siparişsiz ay → hepsi 0', 'u5',
    $q$select count(*) from public.business_earnings({bizF}, '2025-01-01') e
       where e.teslim_siparis_sayisi = 0 and e.gelmedi_siparis_sayisi = 0
         and e.brut_tutar = 0 and e.komisyon_tutar = 0 and e.net_kazanc = 0$q$, 1);
  perform pg_temp.expect_count('kazanç: bu ay (varsayılan) — ücretsiz dönemdeki işletmede komisyon 0', 'u1',
    $q$select count(*) from public.business_earnings({bizA}) e
       where e.ay = date_trunc('month', (now() at time zone 'Europe/Istanbul'))::date
         and e.teslim_siparis_sayisi = 1 and e.teslim_brut = 60.00 and e.teslim_net = 60.00
         and e.gelmedi_brut in (50.00, 100.00) and e.komisyon_tutar = 0$q$, 1);
  perform pg_temp.expect_seq_count('kazanç: teslimde ödemeli sipariş teslim edilince kazanca girer (60 → 180)', array[
    $q$u2: select public.verify_pickup({bizA}, '222222', {oA2})$q$,
    $q$u1: select count(*) from public.business_earnings({bizA}) e
       where e.teslim_siparis_sayisi = 2 and e.teslim_paket_adedi = 3 and e.teslim_brut = 180.00$q$], 1);
  perform pg_temp.expect_error('kazanç: bizA sahibi bizF kazancını göremez → GB002', 'u1',
    $q$select public.business_earnings({bizF}, '2026-03-01')$q$, 'GB002');

  -- ===== takipçi sayısı =====
  perform pg_temp.expect_count('takipçi: bildirimi açık 2 (kapalı olan sayılmaz)', 'u1',
    $q$select public.business_follower_count({bizA})$q$, 2);
  perform pg_temp.expect_count('takipçi: çalışan da görür', 'u2',
    $q$select public.business_follower_count({bizA})$q$, 2);
  perform pg_temp.expect_count('takipçi: işletmeye göre ayrı (bizF 1)', 'u5',
    $q$select public.business_follower_count({bizF})$q$, 1);
  perform pg_temp.expect_seq_count('takipçi: bildirim kapatılınca düşer', array[
    $q$u3: update public.favorites set bildirim = false where business_id = {bizA}$q$,
    $q$u1: select public.business_follower_count({bizA})$q$], 1);
  perform pg_temp.expect_count('takipçi: kontrol — üye favorites satırlarını göremez', 'u1',
    $q$select count(*) from public.favorites where business_id = {bizA}$q$, 0);

  -- ===== paket kuralları (trigger) =====
  perform pg_temp.expect_count('paket: çalışan bugüne paket açar', 'u2',
    $q$with i as (insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                           teslim_baslangic, teslim_bitis)
                  values ({bizA}, 'Yeni paket', 100, 40, 4, now(), now() + interval '1 hour')
                  returning kalan_adet)
       select kalan_adet from i$q$, 4);
  perform pg_temp.expect_count('paket: günde birden fazla paket açılabilir (sınır yok)', 'u2',
    $q$with i as (insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                           teslim_baslangic, teslim_bitis)
                  values ({bizA}, 'Üçüncü', 100, 40, 1, now(), now() + interval '1 hour'),
                         ({bizA}, 'Dördüncü', 100, 40, 1, now(), now() + interval '1 hour')
                  returning 1)
       select count(*) from i$q$, 2);
  perform pg_temp.expect_error('paket: yarına paket açılamaz → GB009', 'u2',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() + interval '1 day',
               now() + interval '1 day' + interval '1 hour')$q$, 'GB009');
  perform pg_temp.expect_error('paket: düne paket açılamaz → GB009', 'u2',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() - interval '1 day',
               now() + interval '1 hour')$q$, 'GB009');
  perform pg_temp.expect_error('paket: teslimi bitmiş paket açılamaz → GB010', 'u2',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() - interval '2 minutes',
               now() - interval '1 minute')$q$, 'GB010');
  perform pg_temp.expect_count('paket: postgres (seed / servis) kurallardan muaf', 'postgres',
    $q$with i as (insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                           teslim_baslangic, teslim_bitis)
                  values ({bizA}, 'Yarın', 100, 40, 1, now() + interval '1 day',
                          now() + interval '1 day' + interval '1 hour')
                  returning 1)
       select count(*) from i$q$, 1);
  perform pg_temp.expect_error('paket: satış başladı → satış fiyatı değişemez (GB011)', 'u2',
    $q$update public.bags set satis_fiyati = 55 where id = {bagA1}$q$, 'GB011');
  perform pg_temp.expect_error('paket: satış başladı → normal fiyat değişemez (GB011)', 'u1',
    $q$update public.bags set normal_fiyat = 160 where id = {bagA1}$q$, 'GB011');
  perform pg_temp.expect_error('paket: satış başladı → teslim bitişi değişemez (GB011)', 'u2',
    $q$update public.bags set teslim_bitis = teslim_bitis + interval '1 hour'
       where id = {bagA1}$q$, 'GB011');
  perform pg_temp.expect_error('paket: satış başladı → teslim başlangıcı değişemez (GB011)', 'u2',
    $q$update public.bags set teslim_baslangic = teslim_baslangic + interval '1 minute'
       where id = {bagA1}$q$, 'GB011');
  perform pg_temp.expect_count('paket: satış başladıktan sonra açıklama ve etiket değişir', 'u2',
    $q$with u as (update public.bags set aciklama = 'Yeni açıklama', etiketler = '{vegan}'
                  where id = {bagA1} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_count('paket: aynı fiyatı yeniden yazmak serbest (değişiklik yok)', 'u2',
    $q$with u as (update public.bags set satis_fiyati = 60, aciklama = 'x'
                  where id = {bagA1} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_count('paket: satış başladıktan sonra adet artar (5 → 6, kalan 2)', 'u2',
    $q$with u as (update public.bags set adet = 6 where id = {bagA1} returning kalan_adet)
       select kalan_adet from u$q$, 2);
  perform pg_temp.expect_error('paket: adet satılanın (4) altına inemez → 23514', 'u2',
    $q$update public.bags set adet = 3 where id = {bagA1}$q$, '23514');
  perform pg_temp.expect_count('paket: satış yokken fiyat ve bitiş saati değişir', 'u2',
    $q$with u as (update public.bags
                  set satis_fiyati = 40, teslim_bitis = teslim_bitis + interval '30 minutes'
                  where id = {bagA2} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_error('paket: teslim günü değiştirilemez → GB009', 'u2',
    $q$update public.bags
       set teslim_baslangic = teslim_baslangic + interval '1 day',
           teslim_bitis = teslim_bitis + interval '1 day'
       where id = {bagA2}$q$, 'GB009');
  perform pg_temp.expect_error('paket: bitiş geçmişe çekilemez → GB010', 'u2',
    $q$update public.bags set teslim_bitis = now() - interval '1 second'
       where id = {bagA2}$q$, 'GB010');
  perform pg_temp.expect_error('paket: teslimi biten paket düzenlenemez → GB010', 'u2',
    $q$update public.bags set aciklama = 'x' where id = {bagAeski}$q$, 'GB010');
  perform pg_temp.expect_error('paket: onaysız işletmenin paketi düzenlenemez → GB008', 'u5',
    $q$update public.bags set aciklama = 'x' where id = {bagP1}$q$, 'GB008');
  perform pg_temp.expect_error('paket: onaysız işletme paket açamaz (RLS 42501)', 'u5',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizP}, 'x', 100, 40, 1, now(), now() + interval '1 hour')$q$, '42501');
  perform pg_temp.expect_error('paket: üye olmayan paket açamaz (RLS 42501, kural hatası değil)', 'u5',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() + interval '1 day',
               now() + interval '1 day' + interval '1 hour')$q$, '42501');
  perform pg_temp.expect_seq_count('paket: create_order kurallara takılmaz (kalan_adet düşer)', array[
    $q$u6: select public.create_order({bagA2}, p_odeme_id => 'pay-x')$q$,
    $q$postgres: select kalan_adet from public.bags where id = {bagA2}$q$], 2);
  perform pg_temp.expect_seq_error('paket: ilk satıştan sonra fiyat kilitlenir', array[
    $q$u6: select public.create_order({bagA2}, p_odeme_id => 'pay-x')$q$,
    $q$u2: update public.bags set satis_fiyati = 40 where id = {bagA2}$q$], 'GB011');

  -- ===== add_bag_quantity =====
  perform pg_temp.expect_count('adet ekle: dönüş yeni kalan_adet (1 + 3)', 'u2',
    $q$select public.add_bag_quantity({bagA1}, 3)$q$, 4);
  perform pg_temp.expect_seq_count('adet ekle: toplam adet de artar (5 → 8), satılan korunur', array[
    $q$u2: select public.add_bag_quantity({bagA1}, 3)$q$,
    $q$postgres: select count(*) from public.bags
       where id = {bagA1} and adet = 8 and kalan_adet = 4$q$], 1);
  perform pg_temp.expect_error('adet ekle: 0 → 22023', 'u2',
    $q$select public.add_bag_quantity({bagA1}, 0)$q$, '22023');
  perform pg_temp.expect_error('adet ekle: teslimi biten paket → GB010', 'u2',
    $q$select public.add_bag_quantity({bagAeski}, 1)$q$, 'GB010');
  perform pg_temp.expect_error('adet ekle: olmayan paket → GB012', 'u2',
    $q$select public.add_bag_quantity(gen_random_uuid(), 1)$q$, 'GB012');
  perform pg_temp.expect_error('adet ekle: onaysız işletme → GB008', 'u5',
    $q$select public.add_bag_quantity({bagP1}, 1)$q$, 'GB008');

  -- ===== verify_pickup: başarılı =====
  perform pg_temp.expect_count('teslim: QR (id + kod) → teslim_edildi, sipariş bilgisi döner', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'teslim_edildi' and r.order_id = {oA1} and r.bag_id = {bagA1}
         and r.baslik = 'Ekmek paketi' and r.musteri_ad = 'Deniz K.' and r.adet = 1
         and r.tutar = 60.00 and r.durum = 'teslim_edildi' and r.odeme_durumu = 'alindi'
         and r.teslim_zamani = now() and r.kalan_deneme is null and r.kilit_bitis is null$q$, 1);
  perform pg_temp.expect_seq_count('teslim: tabloda teslim_edildi, teslim_zamani = şimdi', array[
    $q$u2: select public.verify_pickup({bizA}, '111111', {oA1})$q$,
    $q$postgres: select count(*) from public.orders
       where id = {oA1} and durum = 'teslim_edildi' and teslim_zamani = now()
         and odeme_durumu = 'alindi'$q$], 1);
  perform pg_temp.expect_seq_count('teslim: teslimde ödemede odeme_durumu bekliyor → alindi', array[
    $q$u1: select public.verify_pickup({bizA}, '222222', {oA2})$q$,
    $q$postgres: select count(*) from public.orders
       where id = {oA2} and durum = 'teslim_edildi' and odeme_yontemi = 'teslimde'
         and odeme_durumu = 'alindi' and teslim_zamani is not null$q$], 1);
  perform pg_temp.expect_count('teslim: elle kod (id''siz) → teslim_edildi', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, ' 111111 ') r
       where r.sonuc = 'teslim_edildi' and r.order_id = {oA1}$q$, 1);
  perform pg_temp.expect_seq_count('teslim: başarılı deneme kaydedilir', array[
    $q$u2: select public.verify_pickup({bizA}, '111111', {oA1})$q$,
    $q$postgres: select count(*) from public.pickup_attempts
       where order_id = {oA1} and business_id = {bizA} and user_id = {u2} and basarili$q$], 1);
  perform pg_temp.expect_seq_count('teslim: müşteri my_orders''ta teslim edildi görür', array[
    $q$u2: select public.verify_pickup({bizA}, '111111', {oA1})$q$,
    $q$u3: select count(*) from public.my_orders({oA1})
       where gorunen_durum = 'teslim_edildi' and teslim_zamani is not null$q$], 1);
  perform pg_temp.expect_seq_count('teslim: uçtan uca — create_order → elle kod → teslim', array[
    $q$u6: select set_config('test.son', public.create_order({bagA2}, p_odeme_id => 'pay-x')::text, true)$q$,
    $q$postgres: select set_config('test.kod',
         (select teslim_kodu from public.order_pickup_codes
          where order_id = current_setting('test.son')::uuid), true)$q$,
    $q$u2: select count(*) from public.verify_pickup({bizA}, current_setting('test.kod')) r
       where r.sonuc = 'teslim_edildi' and r.order_id = current_setting('test.son')::uuid
         and r.musteri_ad = 'Yeni S.'$q$], 1);
  perform pg_temp.expect_count('teslim: dönüşte yasak sütun adı yok', 'u2',
    format($q$select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r,
         jsonb_object_keys(to_jsonb(r)) k where k = any (%s)$q$, c_gizli), 0);
  perform pg_temp.expect_count('teslim: dönüşte kod değeri yok', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where to_jsonb(r)::text like '%111111%'$q$, 0);

  -- ===== verify_pickup: reddedilenler =====
  perform pg_temp.expect_seq_count('teslim: ikinci okutma → zaten_teslim (teslim zamanıyla)', array[
    $q$u2: select public.verify_pickup({bizA}, '111111', {oA1})$q$,
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'zaten_teslim' and r.teslim_zamani is not null$q$], 1);
  perform pg_temp.expect_count('teslim: teslim edilmiş sipariş → zaten_teslim', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '333333', {oA3}) r
       where r.sonuc = 'zaten_teslim' and r.teslim_zamani = now() - interval '10 minutes'$q$, 1);
  perform pg_temp.expect_count('teslim: iptal edilmiş sipariş → iptal', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '444444', {oA4}) r
       where r.sonuc = 'iptal'$q$, 1);
  perform pg_temp.expect_count('teslim: bitişi geçmiş → suresi_gecti (bitiş saatiyle)', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '555555', {oG1}) r
       where r.sonuc = 'suresi_gecti' and r.teslim_bitis = now() - interval '1 minute'$q$, 1);
  perform pg_temp.expect_seq_count('teslim: süresi geçen sipariş değişmez (hâlâ odendi)', array[
    $q$u2: select public.verify_pickup({bizA}, '555555', {oG1})$q$,
    $q$postgres: select count(*) from public.orders
       where id = {oG1} and durum = 'odendi' and teslim_zamani is null$q$], 1);
  perform pg_temp.expect_count('teslim: dünün siparişi → bugun_degil', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '777777', {oD1}) r
       where r.sonuc = 'bugun_degil'$q$, 1);
  perform pg_temp.expect_count('teslim: saat başlamadı → erken (sipariş bilgisiyle)', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '888888', {oE1}) r
       where r.sonuc = 'erken' and r.order_id = {oE1} and r.durum = 'odendi'
         and r.teslim_baslangic > now()$q$, 1);
  perform pg_temp.expect_seq_count('teslim: erken uyarısı siparişi değiştirmez', array[
    $q$u2: select public.verify_pickup({bizA}, '888888', {oE1})$q$,
    $q$postgres: select count(*) from public.orders where id = {oE1} and durum = 'odendi'$q$], 1);
  perform pg_temp.expect_count('teslim: erken + p_erken_izin → teslim_edildi', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '888888', {oE1}, true) r
       where r.sonuc = 'teslim_edildi'$q$, 1);
  perform pg_temp.expect_count('teslim: başka işletmenin siparişi (id + doğru kod) → baska_isletme, bilgi yok', 'u1',
    $q$select count(*) from public.verify_pickup({bizA}, '999999', {oFx}) r
       where r.sonuc = 'baska_isletme' and r.order_id is null and r.musteri_ad is null
         and r.tutar is null$q$, 1);
  perform pg_temp.expect_seq_count('teslim: başka işletmenin siparişi teslim edilmez', array[
    $q$u1: select public.verify_pickup({bizA}, '999999', {oFx})$q$,
    $q$postgres: select count(*) from public.orders where id = {oFx} and durum = 'odendi'$q$], 1);
  perform pg_temp.expect_count('teslim: başka işletmenin siparişi + yanlış kod → kod_bulunamadi (varlık sızmaz)', 'u1',
    $q$select count(*) from public.verify_pickup({bizA}, '000000', {oFx}) r
       where r.sonuc = 'kod_bulunamadi' and r.order_id is null$q$, 1);
  perform pg_temp.expect_count('teslim: elle kodla başka işletmenin kodu → kod_bulunamadi', 'u1',
    $q$select count(*) from public.verify_pickup({bizA}, '999999') r
       where r.sonuc = 'kod_bulunamadi'$q$, 1);
  perform pg_temp.expect_count('teslim: olmayan sipariş id''si → kod_bulunamadi', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '111111', gen_random_uuid()) r
       where r.sonuc = 'kod_bulunamadi'$q$, 1);
  perform pg_temp.expect_seq_count('teslim: biçimi bozuk kod → kod_bulunamadi, deneme sayılmaz', array[
    $q$u2: select public.verify_pickup({bizA}, '12345', {oA1})$q$,
    $q$u2: select public.verify_pickup({bizA}, 'abcdef')$q$,
    $q$u2: select public.verify_pickup({bizA}, null)$q$,
    $q$postgres: select count(*) from public.pickup_attempts where business_id = {bizA}$q$], 0);
  perform pg_temp.expect_seq_count('teslim: işletme iptalinden sonra → iptal', array[
    $q$postgres: update public.orders set durum = 'iptal_isletme' where id = {oA1}$q$,
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'iptal'$q$], 1);

  -- ===== verify_pickup: yanlış kod, deneme sınırı, kilit =====
  perform pg_temp.expect_count('yanlış kod: kod_bulunamadi, kalan 4 deneme, sipariş bilgisi yok', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '000000', {oA1}) r
       where r.sonuc = 'kod_bulunamadi' and r.kalan_deneme = 4 and r.kilit_bitis is null
         and r.order_id is null and r.musteri_ad is null$q$, 1);
  perform pg_temp.expect_seq_count('yanlış kod: deneme kaydedilir (hata fırlatılmadığı için kalıcı)', array[
    c_yanlis_a1,
    $q$postgres: select count(*) from public.pickup_attempts
       where order_id = {oA1} and business_id = {bizA} and user_id = {u2} and not basarili$q$], 1);
  perform pg_temp.expect_seq_count('yanlış kod: sipariş değişmez', array[
    c_yanlis_a1,
    $q$postgres: select count(*) from public.orders where id = {oA1} and durum = 'odendi'$q$], 1);
  perform pg_temp.expect_seq_count('yanlış kod: 4 yanlıştan sonra doğru kod çalışır', array_fill(c_yanlis_a1, array[4]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'teslim_edildi'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: 5. yanlış kalan 0 ve kilit bitişini bildirir', array_fill(c_yanlis_a1, array[4]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '000000', {oA1}) r
       where r.sonuc = 'kod_bulunamadi' and r.kalan_deneme = 0
         and r.kilit_bitis = now() + interval '15 minutes'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: 5 yanlıştan sonra DOĞRU kod da reddedilir → kilitli', array_fill(c_yanlis_a1, array[5]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'kilitli' and r.kalan_deneme = 0
         and r.kilit_bitis = now() + interval '15 minutes' and r.order_id is null$q$], 1);
  perform pg_temp.expect_seq_count('kilit: kilitliyken sipariş teslim edilmez', array_fill(c_yanlis_a1, array[5]) || array[
    $q$u2: select public.verify_pickup({bizA}, '111111', {oA1})$q$,
    $q$postgres: select count(*) from public.orders where id = {oA1} and durum = 'odendi'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: kilitliyken denemeler sayılmaz (5''te kalır)', array_fill(c_yanlis_a1, array[8]) || array[
    $q$postgres: select count(*) from public.pickup_attempts where order_id = {oA1}$q$], 5);
  perform pg_temp.expect_seq_count('kilit: elle kodla da kilitli (aynı sipariş)', array_fill(c_yanlis_a1, array[5]) || array[
    $q$u1: select count(*) from public.verify_pickup({bizA}, '111111') r
       where r.sonuc = 'kilitli'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: sipariş başına — başka sipariş etkilenmez', array_fill(c_yanlis_a1, array[5]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '222222', {oA2}) r
       where r.sonuc = 'teslim_edildi'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: 15 dk sonra açılır (kayıtlar 16 dk geri alınır)', array_fill(c_yanlis_a1, array[5]) || array[
    $q$postgres: update public.pickup_attempts
       set olusturma_zamani = now() - interval '16 minutes' where order_id = {oA1}$q$,
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'teslim_edildi'$q$], 1);
  perform pg_temp.expect_seq_count('kilit: 14 dk önceki yanlışlar hâlâ sayılır', array_fill(c_yanlis_a1, array[5]) || array[
    $q$postgres: update public.pickup_attempts
       set olusturma_zamani = now() - interval '14 minutes' where order_id = {oA1}$q$,
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'kilitli' and r.kilit_bitis = now() + interval '1 minute'$q$], 1);
  perform pg_temp.expect_seq_count('elle kod: yanlış deneme işletme sayacına yazılır (order_id null)', array[
    c_yanlis_kod,
    $q$postgres: select count(*) from public.pickup_attempts
       where business_id = {bizA} and order_id is null and not basarili$q$], 1);
  perform pg_temp.expect_count('elle kod: ilk yanlışta kalan 9', 'u2',
    $q$select count(*) from public.verify_pickup({bizA}, '000000') r
       where r.sonuc = 'kod_bulunamadi' and r.kalan_deneme = 9$q$, 1);
  perform pg_temp.expect_seq_count('elle kod: başka işletmenin id''si + yanlış kod da işletme sayacına yazılır', array[
    $q$u1: select public.verify_pickup({bizA}, '000000', {oFx})$q$,
    $q$postgres: select count(*) from public.pickup_attempts
       where business_id = {bizA} and order_id is null and not basarili$q$], 1);
  perform pg_temp.expect_seq_count('elle kod: 10 yanlıştan sonra doğru kod da reddedilir → kilitli', array_fill(c_yanlis_kod, array[10]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111') r
       where r.sonuc = 'kilitli' and r.kilit_bitis = now() + interval '15 minutes'$q$], 1);
  perform pg_temp.expect_seq_count('elle kod: işletme kilidi QR ile kendi siparişini engellemez', array_fill(c_yanlis_kod, array[10]) || array[
    $q$u2: select count(*) from public.verify_pickup({bizA}, '111111', {oA1}) r
       where r.sonuc = 'teslim_edildi'$q$], 1);
  perform pg_temp.expect_seq_count('elle kod: işletme kilidi başka işletmeyi etkilemez', array_fill(c_yanlis_kod, array[10]) || array[
    $q$u5: select count(*) from public.verify_pickup({bizF}, '999999') r
       where r.sonuc = 'teslim_edildi'$q$], 1);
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
