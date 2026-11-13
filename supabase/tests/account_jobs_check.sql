-- =====================================================================
-- account_jobs_check.sql: zamanlanmış işler, auth → users senkronu ve
-- hesap silme için kendi kendine yeten kontrol betiği
-- (migration: *_account_and_jobs.sql).
--
-- Kullanım: `account_and_jobs` migration'ı push edildikten sonra Supabase
-- SQL Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/account_jobs_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen business_rpcs_check.sql ile aynı: `begin`, test verisini kendisi
--   kurar, her kontrol kendi alt işleminde çalışır ve geri alınır, GEÇTİ/
--   KALDI satırları, en üstte ÖZET, `rollback` (hiçbir iz kalmaz).
-- * Adımlar 'kim:sql'; kim = postgres | anon | nosub | u1 … u8.
-- * Saat: veriler `now()`'a göre kurulur; günün her saatinde çalışır
--   (süresi geçmiş paket DÜNKÜ pakettir; gece yarısı sınırı yok). now()
--   tüm betikte sabittir (tek transaction).
-- * mark_no_shows veritabanındaki GERÇEK süresi geçmiş siparişleri de
--   günceller (rollback ile geri alınır); bu yüzden dönüş sayısı değil,
--   test satırları ve "ikinci çalıştırma 0" kontrol edilir.
-- * Edge Function (delete-account) burada sınanamaz; silme, auth.users
--   satırı postgres olarak silinerek sınanır (admin API de aynısını yapar).
--
-- Kullanıcılar:
--   u1 bizA'nın TEK sahibi (onaylı)        → silinemez (GC003)
--   u2 bizA çalışanı; favorisi ve teslim denemesi var → silinebilir
--   u3 "Deniz Kaya" müşteri; AKTİF siparişi var       → silinemez (GC002)
--   u4 "Ece Demir" müşteri; yalnızca geçmiş/süresi geçmiş siparişler,
--      favori, puan                                    → silinebilir
--   u5 bizP'nin tek sahibi (BEKLEMEDE, siparişsiz)    → silinir, işletme de
--   u6, u7 bizC'nin iki sahibi (onaylı)               → biri silinebilir
--   u8 bizR'nin tek sahibi (REDDEDİLDİ ama siparişi var) → silinemez (GC003)
-- Paketler:
--   bagA1   A bugün, açık        bagAdun A dün (teslimi bitti)
--   bagP1   P bugün (siparişsiz) bagR1   R dün
-- Siparişler:
--   oA1 u3 bagA1   odendi online alindi 60            (aktif)
--   oG1 u3 bagAdun odendi online alindi 50 oran 0,10  (bitiş geçti → gelmedi, net 45)
--   oG2 u4 bagAdun odendi teslimde bekliyor 50        (bitiş geçti → gelmedi, kazanç yok)
--   oT1 u4 bagAdun teslim_edildi online 50 oran 0,10  (net 45; puan 5)
--   oI1 u4 bagAdun iptal_musteri iade_edildi
--   oR1 u3 bagR1   teslim_edildi online 40
--   Dünün ayı için bizA kazancı: teslim 1 / net 45, gelmedi 1 / net 45,
--   toplam net 90 — iş çalışmadan önce de sonra da.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',      'a4000000-0000-4000-8000-000000000001'),
  ('u2',      'a4000000-0000-4000-8000-000000000002'),
  ('u3',      'a4000000-0000-4000-8000-000000000003'),
  ('u4',      'a4000000-0000-4000-8000-000000000004'),
  ('u5',      'a4000000-0000-4000-8000-000000000005'),
  ('u6',      'a4000000-0000-4000-8000-000000000006'),
  ('u7',      'a4000000-0000-4000-8000-000000000007'),
  ('u8',      'a4000000-0000-4000-8000-000000000008'),
  ('bizA',    'b4000000-0000-4000-8000-00000000000a'),
  ('bizP',    'b4000000-0000-4000-8000-0000000000b0'),
  ('bizC',    'b4000000-0000-4000-8000-00000000000c'),
  ('bizR',    'b4000000-0000-4000-8000-0000000000d0'),
  ('bagA1',   'c4000000-0000-4000-8000-0000000000a1'),
  ('bagAdun', 'c4000000-0000-4000-8000-0000000000a2'),
  ('bagP1',   'c4000000-0000-4000-8000-0000000000b1'),
  ('bagR1',   'c4000000-0000-4000-8000-0000000000d1'),
  ('oA1',     'd4000000-0000-4000-8000-0000000000a1'),
  ('oG1',     'd4000000-0000-4000-8000-0000000000b1'),
  ('oG2',     'd4000000-0000-4000-8000-0000000000b2'),
  ('oT1',     'd4000000-0000-4000-8000-0000000000c1'),
  ('oI1',     'd4000000-0000-4000-8000-0000000000c2'),
  ('oR1',     'd4000000-0000-4000-8000-0000000000d1');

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
  (pg_temp.id('u1'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u1@example.invalid', '{}', '{"ad":"Sahip Bir"}', now(), now()),
  (pg_temp.id('u2'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u2@example.invalid', '{}', '{"ad":"Çalışan İki"}', now(), now()),
  (pg_temp.id('u3'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u3@example.invalid', '{}', '{"ad":"Deniz Kaya"}', now(), now()),
  (pg_temp.id('u4'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u4@example.invalid', '{}', '{"ad":"Ece Demir"}', now(), now()),
  (pg_temp.id('u5'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u5@example.invalid', '{}', '{"ad":"Bekleyen Sahip"}', now(), now()),
  (pg_temp.id('u6'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u6@example.invalid', '{}', '{"ad":"Ortak Altı"}', now(), now()),
  (pg_temp.id('u7'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u7@example.invalid', '{}', '{"ad":"Ortak Yedi"}', now(), now()),
  (pg_temp.id('u8'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'acc-u8@example.invalid', '{}', '{"ad":"Reddedilen Sahip"}', now(), now());

insert into public.businesses (id, ad, adres, konum, kategori, durum,
                               commission_rate, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'Moda Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9857)'),
   'firin', 'onaylandi', 0.10, now() - interval '400 days', now() - interval '370 days'),
  (pg_temp.id('bizP'), 'Bekleyen Pastane', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9875)'),
   'pastane', 'beklemede', 0.15, null, null),
  (pg_temp.id('bizC'), 'Ortak Kafe', 'Yeldeğirmeni, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0300 40.9900)'),
   'kafe', 'onaylandi', 0.15, now(), now() + interval '1 month'),
  (pg_temp.id('bizR'), 'Reddedilen Market', 'Fikirtepe, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0500 40.9950)'),
   'market', 'reddedildi', 0.15, null, null);

insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
values
  (pg_temp.id('bizA'), 'Sahip Bir',        '1234567890',  'TR330006100519786457841326'),
  (pg_temp.id('bizP'), 'Bekleyen Sahip',   '12345678901', 'TR330006100519786457841326'),
  (pg_temp.id('bizC'), 'Ortak Altı',       '1234567890',  'TR330006100519786457841326'),
  (pg_temp.id('bizR'), 'Reddedilen Sahip', '12345678901', 'TR330006100519786457841326');

insert into public.business_members (user_id, business_id, rol)
values (pg_temp.id('u1'), pg_temp.id('bizA'), 'sahip'),
       (pg_temp.id('u2'), pg_temp.id('bizA'), 'calisan'),
       (pg_temp.id('u5'), pg_temp.id('bizP'), 'sahip'),
       (pg_temp.id('u6'), pg_temp.id('bizC'), 'sahip'),
       (pg_temp.id('u7'), pg_temp.id('bizC'), 'sahip'),
       (pg_temp.id('u8'), pg_temp.id('bizR'), 'sahip');

insert into public.bags (id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis)
values
  (pg_temp.id('bagA1'), pg_temp.id('bizA'), 'Ekmek paketi', '', 150, 60, 5,
   now() - interval '1 hour', now() + interval '3 hours'),
  (pg_temp.id('bagAdun'), pg_temp.id('bizA'), 'Dünkü paket', '', 120, 50, 5,
   now() - interval '1 day', now() - interval '1 day' + interval '1 hour'),
  (pg_temp.id('bagP1'), pg_temp.id('bizP'), 'Bekleyen paket', '', 100, 40, 2,
   now() - interval '1 hour', now() + interval '3 hours'),
  (pg_temp.id('bagR1'), pg_temp.id('bizR'), 'Eski paket', '', 100, 40, 2,
   now() - interval '1 day', now() - interval '1 day' + interval '1 hour');

insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           odeme_id, tutar, commission_rate, adet, teslim_zamani)
values
  (pg_temp.id('oA1'), pg_temp.id('bagA1'),   pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-a1', 60, 0.10, 1, null),
  (pg_temp.id('oG1'), pg_temp.id('bagAdun'), pg_temp.id('u3'), 'odendi',        'online',   'alindi',      'pay-g1', 50, 0.10, 1, null),
  (pg_temp.id('oG2'), pg_temp.id('bagAdun'), pg_temp.id('u4'), 'odendi',        'teslimde', 'bekliyor',    null,     50, 0.10, 1, null),
  (pg_temp.id('oT1'), pg_temp.id('bagAdun'), pg_temp.id('u4'), 'teslim_edildi', 'online',   'alindi',      'pay-t1', 50, 0.10, 1, now() - interval '23 hours 30 minutes'),
  (pg_temp.id('oI1'), pg_temp.id('bagAdun'), pg_temp.id('u4'), 'iptal_musteri', 'online',   'iade_edildi', 'pay-i1', 50, 0.10, 1, null),
  (pg_temp.id('oR1'), pg_temp.id('bagR1'),   pg_temp.id('u3'), 'teslim_edildi', 'online',   'alindi',      'pay-r1', 40, 0,    1, now() - interval '23 hours 30 minutes');

insert into public.order_pickup_codes (order_id, teslim_kodu)
values (pg_temp.id('oA1'), '111111'), (pg_temp.id('oG1'), '222222'),
       (pg_temp.id('oG2'), '333333'), (pg_temp.id('oT1'), '444444'),
       (pg_temp.id('oI1'), '555555'), (pg_temp.id('oR1'), '666666');

-- Satılanlar (insert trigger kalan_adet'i adet'e eşitledi).
update public.bags set kalan_adet = 4 where id = pg_temp.id('bagA1');   -- 5 − 1
update public.bags set kalan_adet = 2 where id = pg_temp.id('bagAdun'); -- 5 − 3
update public.bags set kalan_adet = 1 where id = pg_temp.id('bagR1');   -- 2 − 1

insert into public.reviews (order_id, puan) values (pg_temp.id('oT1'), 5);

insert into public.favorites (user_id, business_id, bildirim)
values (pg_temp.id('u4'), pg_temp.id('bizA'), true),
       (pg_temp.id('u2'), pg_temp.id('bizA'), true);

-- u2'nin (çalışan) yanlış kod denemesi.
insert into public.pickup_attempts (business_id, order_id, user_id, basarili)
values (pg_temp.id('bizA'), pg_temp.id('oA1'), pg_temp.id('u2'), false);

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
declare
  c_is      constant text := $g$postgres: select private.mark_no_shows()$g$;
  c_aralik  constant text := $g$now() - interval '2 days', now() + interval '2 days'$g$;
  -- Dünün ayı için bizA kazancı beklenen değerlerle eşleşiyorsa 1.
  c_kazanc  constant text := $g$u1: select count(*)
       from public.business_earnings(
              {bizA}, (select bg.tarih from public.bags bg where bg.id = {bagAdun})) e
       where e.teslim_siparis_sayisi = 1 and e.teslim_net = 45.00
         and e.gelmedi_siparis_sayisi = 1 and e.gelmedi_brut = 50.00 and e.gelmedi_net = 45.00
         and e.brut_tutar = 100.00 and e.komisyon_tutar = 10.00 and e.net_kazanc = 90.00$g$;
  c_benim   constant text := $g$u3: select count(*) from public.my_orders() o
       where o.gorunen_durum = 'gelmedi'$g$;
  c_isletme constant text := format($g$u1: select count(*) from public.business_orders({bizA}, %s) o
       where o.gorunen_durum = 'gelmedi'$g$, c_aralik);
  c_sil     constant text := $g$postgres: delete from auth.users where id = $g$;
begin
  -- ===== yetkiler =====
  perform pg_temp.expect_count('yetki: altı fonksiyon da security definer ve search_path boş', 'postgres',
    $q$select count(*) from pg_proc p
       where ((p.pronamespace = 'private'::regnamespace
               and p.proname in ('mark_no_shows', 'purge_old_records',
                                 'account_deletion_blocker', 'before_user_delete'))
           or (p.pronamespace = 'public'::regnamespace
               and p.proname in ('handle_user_contact_change', 'account_deletion_check')))
         and p.prosecdef and 'search_path=""' = any (p.proconfig)$q$, 6);
  perform pg_temp.expect_count('yetki: hiçbiri anon / authenticated / PUBLIC''e açık değil', 'postgres',
    $q$select count(*) from pg_proc p
       where ((p.pronamespace = 'private'::regnamespace
               and p.proname in ('mark_no_shows', 'purge_old_records',
                                 'account_deletion_blocker', 'before_user_delete'))
           or (p.pronamespace = 'public'::regnamespace
               and p.proname in ('handle_user_contact_change', 'account_deletion_check')))
         and (has_function_privilege('anon', p.oid, 'execute')
              or has_function_privilege('authenticated', p.oid, 'execute')
              or exists (select 1 from aclexplode(p.proacl) a where a.grantee = 0))$q$, 0);
  perform pg_temp.expect_count('yetki: service_role account_deletion_check çalıştırır', 'postgres',
    $q$select has_function_privilege(
         'service_role', 'public.account_deletion_check(uuid)', 'execute')::int$q$, 1);
  perform pg_temp.expect_error('yetki: authenticated mark_no_shows çağıramaz', 'u1',
    $q$select private.mark_no_shows()$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated purge_old_records çağıramaz', 'u1',
    $q$select private.purge_old_records()$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated account_deletion_check çağıramaz', 'u3',
    $q$select public.account_deletion_check({u3})$q$, '42501');
  perform pg_temp.expect_error('yetki: anon account_deletion_check çağıramaz', 'anon',
    $q$select public.account_deletion_check({u3})$q$, '42501');
  perform pg_temp.expect_count('trigger''lar kurulu (senkron + silme öncesi)', 'postgres',
    $q$select count(*) from pg_trigger t
       where not t.tgisinternal
         and ((t.tgrelid = 'auth.users'::regclass and t.tgname = 'on_auth_user_contact_changed')
           or (t.tgrelid = 'public.users'::regclass and t.tgname = 'users_before_delete'))$q$, 2);
  perform pg_temp.expect_count('cron: iki iş doğru takvimle ve etkin', 'postgres',
    $q$select count(*) from cron.job j
       where j.active
         and ((j.jobname = 'gelmedi-isaretle' and j.schedule = '*/15 * * * *'
               and j.command = 'select private.mark_no_shows()')
           or (j.jobname = 'gunluk-temizlik' and j.schedule = '30 0 * * *'
               and j.command = 'select private.purge_old_records()'))$q$, 2);

  -- ===== gelmedi işi =====
  perform pg_temp.expect_seq_count('gelmedi: işten ÖNCE kazanç beklenen değerde', array[c_kazanc], 1);
  perform pg_temp.expect_seq_count('gelmedi: işten SONRA kazanç aynı', array[c_is, c_kazanc], 1);
  perform pg_temp.expect_seq_count('gelmedi: işten ÖNCE my_orders gorunen_durum gelmedi = 1', array[c_benim], 1);
  perform pg_temp.expect_seq_count('gelmedi: işten SONRA my_orders aynı', array[c_is, c_benim], 1);
  perform pg_temp.expect_seq_count('gelmedi: işten ÖNCE business_orders gorunen_durum gelmedi = 2', array[c_isletme], 2);
  perform pg_temp.expect_seq_count('gelmedi: işten SONRA business_orders aynı', array[c_is, c_isletme], 2);
  perform pg_temp.expect_seq_count('gelmedi: işten SONRA my_orders''ta tablo durumu da gelmedi', array[c_is,
    $q$u3: select count(*) from public.my_orders() o
       where o.id = {oG1} and o.durum = 'gelmedi' and o.gorunen_durum = 'gelmedi'$q$], 1);
  perform pg_temp.expect_seq_count('gelmedi: süresi geçmiş online sipariş gelmedi olur, ödeme alindi kalır', array[c_is,
    $q$postgres: select count(*) from public.orders o
       where o.id = {oG1} and o.durum = 'gelmedi' and o.odeme_durumu = 'alindi'
         and o.teslim_zamani is null$q$], 1);
  perform pg_temp.expect_seq_count('gelmedi: süresi geçmiş teslimde ödemeli gelmedi olur, ödeme bekliyor kalır', array[c_is,
    $q$postgres: select count(*) from public.orders o
       where o.id = {oG2} and o.durum = 'gelmedi' and o.odeme_durumu = 'bekliyor'$q$], 1);
  perform pg_temp.expect_seq_count('gelmedi: süresi geçmemiş aktif siparişe dokunulmaz', array[c_is,
    $q$postgres: select count(*) from public.orders o
       where o.id = {oA1} and o.durum = 'odendi' and o.odeme_durumu = 'alindi'$q$], 1);
  perform pg_temp.expect_seq_count('gelmedi: teslim edilmiş ve iptal siparişlere dokunulmaz', array[c_is,
    $q$postgres: select count(*) from public.orders o
       where (o.id in ({oT1}, {oR1}) and o.durum = 'teslim_edildi' and o.teslim_zamani is not null
              and o.odeme_durumu = 'alindi')
          or (o.id = {oI1} and o.durum = 'iptal_musteri' and o.odeme_durumu = 'iade_edildi')$q$], 3);
  perform pg_temp.expect_seq_count('gelmedi: stok geri verilmez', array[c_is,
    $q$postgres: select kalan_adet from public.bags where id = {bagAdun}$q$], 2);
  perform pg_temp.expect_seq_count('gelmedi: en az iki siparişi günceller', array[
    $q$postgres: select (private.mark_no_shows() >= 2)::int$q$], 1);
  perform pg_temp.expect_seq_count('gelmedi: ikinci çalıştırma değişiklik yapmaz (0)', array[c_is,
    $q$postgres: select private.mark_no_shows()$q$], 0);
  perform pg_temp.expect_seq_count('gelmedi: işten sonra süresi geçmiş odendi sipariş kalmaz', array[c_is,
    $q$postgres: select count(*) from public.orders o join public.bags bg on bg.id = o.bag_id
       where o.durum = 'odendi' and now() >= bg.teslim_bitis$q$], 0);
  perform pg_temp.expect_seq_count('gelmedi: işten sonra aktif sipariş hâlâ aktif listede', array[c_is,
    $q$u3: select count(*) from public.my_orders(null, true) o where o.id = {oA1}$q$], 1);

  -- ===== temizlik =====
  perform pg_temp.expect_seq_count('temizlik: 30 günden eski deneme silinir, yenisi kalır', array[
    $q$postgres: insert into public.pickup_attempts (business_id, order_id, user_id, basarili, olusturma_zamani)
       values ({bizA}, {oA1}, {u2}, false, now() - interval '31 days'),
              ({bizA}, null,  {u2}, false, now() - interval '29 days')$q$,
    $q$postgres: select private.purge_old_records()$q$,
    $q$postgres: select count(*) from public.pickup_attempts a where a.business_id = {bizA}$q$], 2);
  perform pg_temp.expect_seq_count('temizlik: son 15 dakikanın denemesi (kilit sayımı) durur', array[
    $q$postgres: select private.purge_old_records()$q$,
    $q$postgres: select count(*) from public.pickup_attempts a
       where a.order_id = {oA1} and not a.basarili
         and a.olusturma_zamani > now() - interval '15 minutes'$q$], 1);

  -- ===== auth → users senkronu =====
  perform pg_temp.expect_seq_count('senkron: telefon değişince public.users güncellenir', array[
    $q$postgres: update auth.users set phone = '900000000041' where id = {u4}$q$,
    $q$postgres: select count(*) from public.users u
       where u.id = {u4} and u.telefon = '900000000041' and u.email = 'acc-u4@example.invalid'$q$], 1);
  perform pg_temp.expect_seq_count('senkron: e-posta değişince public.users güncellenir', array[
    $q$postgres: update auth.users set email = 'acc-u4-yeni@example.invalid' where id = {u4}$q$,
    $q$postgres: select count(*) from public.users u
       where u.id = {u4} and u.email = 'acc-u4-yeni@example.invalid' and u.telefon is null$q$], 1);
  perform pg_temp.expect_seq_count('senkron: telefon kaldırılınca null olur', array[
    $q$postgres: update auth.users set phone = '900000000041' where id = {u4}$q$,
    $q$postgres: update auth.users set phone = null where id = {u4}$q$,
    $q$postgres: select count(*) from public.users u where u.id = {u4} and u.telefon is null$q$], 1);
  perform pg_temp.expect_seq_count('senkron: ilgisiz sütun güncellemesi public.users''a dokunmaz', array[
    $q$postgres: update public.users set telefon = 'elle' where id = {u4}$q$,
    $q$postgres: update auth.users set updated_at = now(), raw_user_meta_data = '{"ad":"Başka"}' where id = {u4}$q$,
    $q$postgres: select count(*) from public.users u
       where u.id = {u4} and u.telefon = 'elle' and u.ad = 'Ece Demir'$q$], 1);
  perform pg_temp.expect_seq_count('senkron: başka kullanıcının satırı değişmez', array[
    $q$postgres: update auth.users set phone = '900000000041' where id = {u4}$q$,
    $q$postgres: select count(*) from public.users u where u.id = {u3} and u.telefon is null$q$], 1);
  perform pg_temp.expect_seq_count('senkron: kullanıcı yeni telefonunu kendi satırında görür', array[
    $q$postgres: update auth.users set phone = '900000000041' where id = {u4}$q$,
    $q$u4: select count(*) from public.users u where u.telefon = '900000000041'$q$], 1);

  -- ===== silme ön kontrolü =====
  perform pg_temp.expect_error('ön kontrol: aktif sipariş → GC002', 'postgres',
    $q$select public.account_deletion_check({u3})$q$, 'GC002', '{"aktif_siparis": 1}');
  perform pg_temp.expect_count('ön kontrol: yalnızca süresi geçmiş / geçmiş siparişi olan geçer', 'postgres',
    $q$select count(*) from (select public.account_deletion_check({u4})) s$q$, 1);
  perform pg_temp.expect_seq_count('ön kontrol: aktif sipariş iptal edilince geçer', array[
    $q$postgres: update public.orders set durum = 'iptal_musteri' where id = {oA1}$q$,
    $q$postgres: select count(*) from (select public.account_deletion_check({u3})) s$q$], 1);
  perform pg_temp.expect_error('ön kontrol: onaylı işletmenin tek sahibi → GC003', 'postgres',
    $q$select public.account_deletion_check({u1})$q$, 'GC003', '{"isletme_sayisi": 1}');
  perform pg_temp.expect_error('ön kontrol: onaysız ama siparişi olan işletmenin tek sahibi → GC003', 'postgres',
    $q$select public.account_deletion_check({u8})$q$, 'GC003', '{"isletme_sayisi": 1}');
  perform pg_temp.expect_count('ön kontrol: çalışan geçer', 'postgres',
    $q$select count(*) from (select public.account_deletion_check({u2})) s$q$, 1);
  perform pg_temp.expect_count('ön kontrol: bekleyen siparişsiz işletmenin tek sahibi geçer', 'postgres',
    $q$select count(*) from (select public.account_deletion_check({u5})) s$q$, 1);
  perform pg_temp.expect_count('ön kontrol: iki sahipli işletmenin sahibi geçer', 'postgres',
    $q$select count(*) from (select public.account_deletion_check({u6})) s$q$, 1);
  perform pg_temp.expect_count('ön kontrol: olmayan kullanıcı geçer', 'postgres',
    $q$select count(*) from (select public.account_deletion_check(
         'a4000000-0000-4000-8000-0000000000ff')) s$q$, 1);
  perform pg_temp.expect_error('ön kontrol: boş id → 22023', 'postgres',
    $q$select public.account_deletion_check(null)$q$, '22023');

  -- ===== silme (auth.users satırı postgres olarak silinir) =====
  perform pg_temp.expect_seq_error('silme: aktif siparişi olan hesap silinemez → GC002',
    array[c_sil || '{u3}'], 'GC002', '{"aktif_siparis": 1}');
  perform pg_temp.expect_seq_error('silme: onaylı işletmenin tek sahibi silinemez → GC003',
    array[c_sil || '{u1}'], 'GC003', '{"isletme_sayisi": 1}');
  perform pg_temp.expect_seq_error('silme: siparişli onaysız işletmenin tek sahibi silinemez → GC003',
    array[c_sil || '{u8}'], 'GC003');

  -- müşteri (u4)
  perform pg_temp.expect_seq_count('silme: müşterinin public.users satırı silinir', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.users where id = {u4}$q$], 0);
  perform pg_temp.expect_seq_count('silme: müşterinin favorileri silinir', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.favorites where user_id = {u4}$q$], 0);
  perform pg_temp.expect_seq_count('silme: siparişler kalır, user_id null olur', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.orders o
       where o.id in ({oG2}, {oT1}, {oI1}) and o.user_id is null$q$], 3);
  perform pg_temp.expect_seq_count('silme: sipariş tutarı, durumu ve kodu aynen kalır', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.orders o
       join public.order_pickup_codes c on c.order_id = o.id
       where o.id = {oT1} and o.durum = 'teslim_edildi' and o.tutar = 50
         and o.commission_rate = 0.10 and o.odeme_durumu = 'alindi'$q$], 1);
  perform pg_temp.expect_seq_count('silme: puan kalır (anonim)', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.reviews r where r.order_id = {oT1} and r.puan = 5$q$], 1);
  perform pg_temp.expect_seq_count('silme: işletmenin puanı değişmez', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.business_rating({bizA}) r
       where r.degerlendirme_sayisi = 1 and r.puan = 5$q$], 1);
  perform pg_temp.expect_seq_count('silme: işletme siparişi görmeye devam eder, müşteri adı boş', array[c_sil || '{u4}',
    format($q$u1: select count(*) from public.business_orders({bizA}, %s) o
       where o.id in ({oG2}, {oT1}, {oI1}) and o.musteri_ad is null$q$, c_aralik)], 3);
  perform pg_temp.expect_seq_count('silme: silmeden önce işletme müşteri adını görüyordu', array[
    format($q$u1: select count(*) from public.business_orders({bizA}, %s) o
       where o.id in ({oG2}, {oT1}, {oI1}) and o.musteri_ad = 'Ece D.'$q$, c_aralik)], 3);
  perform pg_temp.expect_seq_count('silme: işletmenin kazancı değişmez', array[c_sil || '{u4}', c_kazanc], 1);
  perform pg_temp.expect_seq_count('silme: başka müşterinin siparişleri etkilenmez', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.orders o where o.user_id = {u3}$q$], 3);
  perform pg_temp.expect_seq_count('silme: gelmedi işinden sonra da silinebilir', array[c_is, c_sil || '{u4}',
    $q$postgres: select count(*) from public.orders o
       where o.id = {oG2} and o.user_id is null and o.durum = 'gelmedi'$q$], 1);

  -- çalışan (u2)
  perform pg_temp.expect_seq_count('silme: çalışanın üyeliği silinir, işletme ve sahibi durur', array[c_sil || '{u2}',
    $q$postgres: select count(*) from public.business_members m where m.business_id = {bizA}$q$], 1);
  perform pg_temp.expect_seq_count('silme: pickup_attempts kalır, user_id null olur', array[c_sil || '{u2}',
    $q$postgres: select count(*) from public.pickup_attempts a
       where a.business_id = {bizA} and a.order_id = {oA1} and a.user_id is null$q$], 1);
  perform pg_temp.expect_seq_count('silme: çalışan silinince kişiye bağlı deneme kalmaz', array[c_sil || '{u2}',
    $q$postgres: select count(*) from public.pickup_attempts a where a.user_id = {u2}$q$], 0);

  -- bekleyen işletmenin tek sahibi (u5)
  perform pg_temp.expect_seq_count('silme: bekleyen tek-sahip işletme hesapla birlikte silinir', array[c_sil || '{u5}',
    $q$postgres: select count(*) from public.businesses where id = {bizP}$q$], 0);
  perform pg_temp.expect_seq_count('silme: o işletmenin business_private satırı (IBAN, vergi no) silinir', array[c_sil || '{u5}',
    $q$postgres: select count(*) from public.business_private where business_id = {bizP}$q$], 0);
  perform pg_temp.expect_seq_count('silme: o işletmenin paketleri ve üyelikleri silinir', array[c_sil || '{u5}',
    $q$postgres: select (select count(*) from public.bags where business_id = {bizP})
                      + (select count(*) from public.business_members where business_id = {bizP})$q$], 0);
  perform pg_temp.expect_seq_count('silme: başka işletmelere dokunulmaz', array[c_sil || '{u5}',
    $q$postgres: select count(*) from public.businesses where id in ({bizA}, {bizC}, {bizR})$q$], 3);

  -- iki sahipli işletme (u6, u7)
  perform pg_temp.expect_seq_count('silme: iki sahipten biri silinir, onaylı işletme ve özel bilgisi durur', array[c_sil || '{u6}',
    $q$postgres: select count(*) from public.businesses b
       join public.business_private bp on bp.business_id = b.id
       join public.business_members m on m.business_id = b.id
       where b.id = {bizC} and b.durum = 'onaylandi' and m.user_id = {u7} and m.rol = 'sahip'$q$], 1);
  perform pg_temp.expect_seq_error('silme: kalan sahip artık tek sahiptir → GC003', array[c_sil || '{u6}',
    $q$postgres: select public.account_deletion_check({u7})$q$], 'GC003', '{"isletme_sayisi": 1}');
  perform pg_temp.expect_seq_error('silme: kalan tek sahip silinemez → GC003', array[c_sil || '{u6}',
    c_sil || '{u7}'], 'GC003');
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
