-- =====================================================================
-- rls_check.sql: RLS politikaları ve tablo/sütun yetkileri için
-- kendi kendine yeten kontrol betiği (migration: *_rls_policies.sql).
--
-- Kullanım: `rls_policies` migration'ı push edildikten sonra Supabase
-- SQL Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/rls_check.sql`). Postgres rolüyle çalışır.
--
-- * `begin` ile başlar, test verisini (auth.users dahil) kendisi
--   oluşturur, `rollback` ile biter: veritabanında hiçbir iz kalmaz.
-- * Her kontrol `set_config('role', ...)` (= set local role) ve
--   `request.jwt.claims` ile ilgili rolün yerine geçer; kendi alt
--   işleminde çalışır ve sonunda geri alınır, kontroller birbirini
--   etkilemez.
-- * Sonuç: her kontrol için GEÇTİ/KALDI satırı, en üstte ÖZET satırı
--   (SQL Editor satır döndüren son sonucu gösterir).
--
-- Kişiler (sabit uuid'ler, gerçek veriyle çakışmaz):
--   u1 = A işletmesinin sahibi     u2 = A işletmesinin çalışanı
--   u3 = müşteri 1                 u4 = müşteri 2
--   u5 = B işletmesinin sahibi (B beklemede)
-- Veri:
--   bizA onaylı, bizB beklemede; bagA (A, adet 5, 3 satıldı), bagB (B)
--   o1 = u3, teslim edildi, puanlı   o2 = u4, aktif (odendi)
--   o3 = u3, teslim edildi, puansız  favori: u3 → A
-- Kontrol SQL'lerinde {u1}, {bizA}, {bagA}, {o1} ... yer tutucuları
-- uuid sabitleriyle değiştirilir.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',   'a0000000-0000-4000-8000-000000000001'),
  ('u2',   'a0000000-0000-4000-8000-000000000002'),
  ('u3',   'a0000000-0000-4000-8000-000000000003'),
  ('u4',   'a0000000-0000-4000-8000-000000000004'),
  ('u5',   'a0000000-0000-4000-8000-000000000005'),
  ('bizA', 'b0000000-0000-4000-8000-00000000000a'),
  ('bizB', 'b0000000-0000-4000-8000-00000000000b'),
  ('bagA', 'c0000000-0000-4000-8000-00000000000a'),
  ('bagB', 'c0000000-0000-4000-8000-00000000000b'),
  ('o1',   'd0000000-0000-4000-8000-000000000001'),
  ('o2',   'd0000000-0000-4000-8000-000000000002'),
  ('o3',   'd0000000-0000-4000-8000-000000000003');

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

-- Çağıranı `p_kim` yapar: 'anon' ya da u1..u5 (authenticated).
-- is_local = true: alt işlem geri alınınca rol de postgres'e döner.
create function pg_temp.login(p_kim text)
returns void
language plpgsql
as $f$
begin
  if p_kim = 'anon' then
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
    -- Etkileri (ve rol değişikliğini) geri almak için alt işlemi boz.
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

-- p_sql belirtilen SQLSTATE ile hata vermeli (42501 = yetki/RLS,
-- 23514 = check, 23503 = foreign key).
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
   'rls-u1@example.invalid', '{}', '{"ad":"Sahip A"}', now(), now()),
  (pg_temp.id('u2'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'rls-u2@example.invalid', '{}', '{"ad":"Çalışan A"}', now(), now()),
  (pg_temp.id('u3'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'rls-u3@example.invalid', '{}', '{"ad":"Müşteri 1"}', now(), now()),
  (pg_temp.id('u4'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'rls-u4@example.invalid', '{}', '{"ad":"Müşteri 2"}', now(), now()),
  (pg_temp.id('u5'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'rls-u5@example.invalid', '{}', '{"ad":"Sahip B"}', now(), now());
-- public.users satırlarını handle_new_user trigger'ı oluşturur.

insert into public.businesses (id, ad, adres, konum, kategori, durum, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'RLS Test Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9830)'),
   'firin', 'onaylandi', now(), now() + interval '1 month'),
  (pg_temp.id('bizB'), 'RLS Test Pastanesi', 'Fenerbahçe, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0400 40.9700)'),
   'pastane', 'beklemede', null, null);

insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
values
  (pg_temp.id('bizA'), 'Sahip A', '1234567890', 'TR000000000000000000000001'),
  (pg_temp.id('bizB'), 'Sahip B', '12345678901', 'TR000000000000000000000002');

insert into public.business_members (user_id, business_id, rol)
values
  (pg_temp.id('u1'), pg_temp.id('bizA'), 'sahip'),
  (pg_temp.id('u2'), pg_temp.id('bizA'), 'calisan'),
  (pg_temp.id('u5'), pg_temp.id('bizB'), 'sahip');

insert into public.bags (id, business_id, baslik, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis)
values
  (pg_temp.id('bagA'), pg_temp.id('bizA'), 'Sürpriz fırın paketi', 150, 60, 5,
   now() + interval '3 hours', now() + interval '4 hours'),
  (pg_temp.id('bagB'), pg_temp.id('bizB'), 'Sürpriz pastane paketi', 200, 80, 3,
   now() + interval '3 hours', now() + interval '4 hours');

-- 3 sipariş = 3 satış (insert trigger kalan_adet'i adet'e eşitledi).
update public.bags set kalan_adet = 2 where id = pg_temp.id('bagA');

insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           tutar, commission_rate, teslim_zamani)
values
  (pg_temp.id('o1'), pg_temp.id('bagA'), pg_temp.id('u3'), 'teslim_edildi', 'online', 'alindi', 60, 0, now()),
  (pg_temp.id('o2'), pg_temp.id('bagA'), pg_temp.id('u4'), 'odendi',        'online', 'alindi', 60, 0, null),
  (pg_temp.id('o3'), pg_temp.id('bagA'), pg_temp.id('u3'), 'teslim_edildi', 'online', 'alindi', 60, 0, now());

insert into public.order_pickup_codes (order_id, teslim_kodu)
values
  (pg_temp.id('o1'), '111111'),
  (pg_temp.id('o2'), '222222'),
  (pg_temp.id('o3'), '333333');

insert into public.favorites (user_id, business_id)
values (pg_temp.id('u3'), pg_temp.id('bizA'));

insert into public.reviews (order_id, puan)
values (pg_temp.id('o1'), 5);

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
begin
  -- ===== anon (giriş öncesi göz atma) =====
  perform pg_temp.expect_count('anon: bags listesini hatasız okur (tüm tablo)', 'anon',
    $q$select least(count(*), 1) from (select * from public.bags) s$q$, 1);
  perform pg_temp.expect_count('anon: yalnızca onaylı işletmenin paketini görür', 'anon',
    $q$select count(*) from public.bags where id in ({bagA}, {bagB})$q$, 1);
  perform pg_temp.expect_count('anon: işletmenin herkese açık sütunlarını okur, yalnızca onaylı', 'anon',
    $q$select count(*) from (select id, ad, adres, konum, kategori, durum from public.businesses
                              where id in ({bizA}, {bizB})) s$q$, 1);
  perform pg_temp.expect_count('anon: bags ⋈ businesses (keşfet sorgusu) hatasız', 'anon',
    $q$select count(*) from public.bags b join public.businesses x on x.id = b.business_id
       where b.id in ({bagA}, {bagB})$q$, 1);
  perform pg_temp.expect_error('anon: businesses.commission_rate okunamaz', 'anon',
    $q$select commission_rate from public.businesses$q$, '42501');
  perform pg_temp.expect_error('anon: business_private okunamaz', 'anon',
    $q$select * from public.business_private$q$, '42501');
  perform pg_temp.expect_error('anon: business_members okunamaz', 'anon',
    $q$select * from public.business_members$q$, '42501');
  perform pg_temp.expect_error('anon: users okunamaz', 'anon',
    $q$select * from public.users$q$, '42501');
  perform pg_temp.expect_error('anon: favorites okunamaz', 'anon',
    $q$select * from public.favorites$q$, '42501');
  perform pg_temp.expect_error('anon: orders okunamaz', 'anon',
    $q$select id from public.orders$q$, '42501');
  perform pg_temp.expect_error('anon: order_pickup_codes okunamaz', 'anon',
    $q$select * from public.order_pickup_codes$q$, '42501');
  perform pg_temp.expect_error('anon: reviews okunamaz', 'anon',
    $q$select * from public.reviews$q$, '42501');
  perform pg_temp.expect_error('anon: paket ekleyemez', 'anon',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() + interval '3 hours', now() + interval '4 hours')$q$, '42501');
  perform pg_temp.expect_error('anon: işletme güncelleyemez', 'anon',
    $q$update public.businesses set ad = 'x' where id = {bizA}$q$, '42501');

  -- ===== müşteri 1 (u3) =====
  perform pg_temp.expect_count('müşteri: users tablosunda yalnızca kendi satırını görür', 'u3',
    $q$select count(*) from public.users where id in ({u1}, {u2}, {u3}, {u4}, {u5})$q$, 1);
  perform pg_temp.expect_count('müşteri: kendi adını günceller', 'u3',
    $q$with u as (update public.users set ad = 'Yeni Ad' where id = {u3} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_count('müşteri: başkasının adını güncelleyemez (0 satır)', 'u3',
    $q$with u as (update public.users set ad = 'x' where id = {u4} returning 1)
       select count(*) from u$q$, 0);
  perform pg_temp.expect_error('müşteri: is_admin güncelleyemez', 'u3',
    $q$update public.users set is_admin = true where id = {u3}$q$, '42501');
  perform pg_temp.expect_error('müşteri: email güncelleyemez', 'u3',
    $q$update public.users set email = 'x@example.invalid' where id = {u3}$q$, '42501');
  perform pg_temp.expect_count('müşteri: yalnızca onaylı işletmeyi görür', 'u3',
    $q$select count(*) from public.businesses where id in ({bizA}, {bizB})$q$, 1);
  perform pg_temp.expect_error('müşteri: businesses.commission_rate okunamaz', 'u3',
    $q$select commission_rate from public.businesses$q$, '42501');
  perform pg_temp.expect_error('müşteri: businesses.free_until okunamaz', 'u3',
    $q$select free_until from public.businesses$q$, '42501');
  perform pg_temp.expect_error('müşteri: businesses üzerinde select * kapalı (gizli sütun)', 'u3',
    $q$select * from public.businesses$q$, '42501');
  perform pg_temp.expect_count('müşteri: işletmeyi güncelleyemez (0 satır)', 'u3',
    $q$with u as (update public.businesses set ad = 'x' where id = {bizA} returning 1)
       select count(*) from u$q$, 0);
  perform pg_temp.expect_count('müşteri: business_private göremez', 'u3',
    $q$select count(*) from public.business_private where business_id in ({bizA}, {bizB})$q$, 0);
  perform pg_temp.expect_count('müşteri: business_members göremez', 'u3',
    $q$select count(*) from public.business_members where business_id in ({bizA}, {bizB})$q$, 0);
  perform pg_temp.expect_count('müşteri: yalnızca onaylı işletmenin paketini görür', 'u3',
    $q$select count(*) from public.bags where id in ({bagA}, {bagB})$q$, 1);
  perform pg_temp.expect_error('müşteri: paket ekleyemez', 'u3',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 1, now() + interval '3 hours', now() + interval '4 hours')$q$, '42501');
  perform pg_temp.expect_count('müşteri: paket güncelleyemez (0 satır)', 'u3',
    $q$with u as (update public.bags set baslik = 'x' where id = {bagA} returning 1)
       select count(*) from u$q$, 0);
  perform pg_temp.expect_count('müşteri: yalnızca kendi siparişlerini görür', 'u3',
    $q$select count(*) from public.orders where id in ({o1}, {o2}, {o3})$q$, 2);
  perform pg_temp.expect_error('müşteri: orders.commission_rate okunamaz', 'u3',
    $q$select commission_rate from public.orders$q$, '42501');
  perform pg_temp.expect_error('müşteri: orders.odeme_id okunamaz', 'u3',
    $q$select odeme_id from public.orders$q$, '42501');
  perform pg_temp.expect_error('müşteri: sipariş ekleyemez', 'u3',
    $q$insert into public.orders (bag_id, user_id, odeme_durumu, tutar, commission_rate)
       values ({bagA}, {u3}, 'alindi', 60, 0)$q$, '42501');
  perform pg_temp.expect_error('müşteri: sipariş durumunu güncelleyemez', 'u3',
    $q$update public.orders set durum = 'iptal_musteri' where id = {o1}$q$, '42501');
  perform pg_temp.expect_error('müşteri: sipariş silemez', 'u3',
    $q$delete from public.orders where id = {o1}$q$, '42501');
  perform pg_temp.expect_count('müşteri: kendi teslim kodlarını görür', 'u3',
    $q$select count(*) from public.order_pickup_codes where order_id in ({o1}, {o2}, {o3})$q$, 2);
  perform pg_temp.expect_error('müşteri: teslim kodu yazamaz', 'u3',
    $q$update public.order_pickup_codes set teslim_kodu = '000000' where order_id = {o1}$q$, '42501');
  perform pg_temp.expect_count('müşteri: kendi puanını görür', 'u3',
    $q$select count(*) from public.reviews r where r.order_id in ({o1}, {o2}, {o3})$q$, 1);
  perform pg_temp.expect_count('müşteri: kendi teslim edilmiş siparişine puan ekler', 'u3',
    $q$with i as (insert into public.reviews (order_id, puan) values ({o3}, 4) returning 1)
       select count(*) from i$q$, 1);
  perform pg_temp.expect_error('müşteri: yorum yazamaz (2. aşama)', 'u3',
    $q$insert into public.reviews (order_id, puan, yorum) values ({o3}, 4, 'güzel')$q$, '42501');
  perform pg_temp.expect_error('müşteri: puanı güncelleyemez', 'u3',
    $q$update public.reviews set puan = 1 where order_id = {o1}$q$, '42501');
  perform pg_temp.expect_count('müşteri: kendi favorisini görür', 'u3',
    $q$select count(*) from public.favorites where business_id in ({bizA}, {bizB})$q$, 1);
  perform pg_temp.expect_count('müşteri: favori bildirimini günceller', 'u3',
    $q$with u as (update public.favorites set bildirim = false
                  where user_id = {u3} and business_id = {bizA} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_count('müşteri: kendi favorisini siler', 'u3',
    $q$with d as (delete from public.favorites
                  where user_id = {u3} and business_id = {bizA} returning 1)
       select count(*) from d$q$, 1);

  -- ===== müşteri 2 (u4): başkasının verisi =====
  perform pg_temp.expect_count('başka müşteri: diğerinin siparişlerini göremez', 'u4',
    $q$select count(*) from public.orders where id in ({o1}, {o3})$q$, 0);
  perform pg_temp.expect_count('başka müşteri: yalnızca kendi siparişini görür', 'u4',
    $q$select count(*) from public.orders where id in ({o1}, {o2}, {o3})$q$, 1);
  perform pg_temp.expect_count('başka müşteri: diğerinin teslim kodunu göremez', 'u4',
    $q$select count(*) from public.order_pickup_codes where order_id in ({o1}, {o3})$q$, 0);
  perform pg_temp.expect_count('başka müşteri: diğerinin puanını göremez', 'u4',
    $q$select count(*) from public.reviews where order_id in ({o1}, {o3})$q$, 0);
  perform pg_temp.expect_count('başka müşteri: diğerinin favorisini göremez', 'u4',
    $q$select count(*) from public.favorites where user_id = {u3}$q$, 0);
  perform pg_temp.expect_count('başka müşteri: diğerinin favorisini güncelleyemez (0 satır)', 'u4',
    $q$with u as (update public.favorites set bildirim = false where user_id = {u3} returning 1)
       select count(*) from u$q$, 0);
  perform pg_temp.expect_count('başka müşteri: diğerinin favorisini silemez (0 satır)', 'u4',
    $q$with d as (delete from public.favorites where user_id = {u3} returning 1)
       select count(*) from d$q$, 0);
  perform pg_temp.expect_count('müşteri: onaylı işletmeyi favoriler', 'u4',
    $q$with i as (insert into public.favorites (user_id, business_id) values ({u4}, {bizA}) returning 1)
       select count(*) from i$q$, 1);
  perform pg_temp.expect_error('müşteri: beklemedeki işletmeyi favorileyemez', 'u4',
    $q$insert into public.favorites (user_id, business_id) values ({u4}, {bizB})$q$, '42501');
  perform pg_temp.expect_error('müşteri: başkası adına favori ekleyemez', 'u4',
    $q$insert into public.favorites (user_id, business_id) values ({u3}, {bizA})$q$, '42501');
  perform pg_temp.expect_error('müşteri: teslim edilmemiş siparişe puan veremez', 'u4',
    $q$insert into public.reviews (order_id, puan) values ({o2}, 5)$q$, '42501');
  perform pg_temp.expect_error('müşteri: başkasının siparişine puan veremez', 'u4',
    $q$insert into public.reviews (order_id, puan) values ({o3}, 1)$q$, '42501');

  -- ===== çalışan (u2, A) =====
  perform pg_temp.expect_count('çalışan: kendi işletmesini görür', 'u2',
    $q$select count(*) from public.businesses where id = {bizA}$q$, 1);
  perform pg_temp.expect_count('çalışan: business_private (IBAN) göremez', 'u2',
    $q$select count(*) from public.business_private where business_id = {bizA}$q$, 0);
  perform pg_temp.expect_count('çalışan: işletmeyi güncelleyemez (0 satır)', 'u2',
    $q$with u as (update public.businesses set ad = 'x' where id = {bizA} returning 1)
       select count(*) from u$q$, 0);
  perform pg_temp.expect_count('çalışan: yalnızca kendi üyeliğini görür', 'u2',
    $q$select count(*) from public.business_members where business_id = {bizA}$q$, 1);
  perform pg_temp.expect_count('çalışan: işletmesinin siparişlerini görür', 'u2',
    $q$select count(*) from public.orders where id in ({o1}, {o2}, {o3})$q$, 3);
  perform pg_temp.expect_count('çalışan: teslim kodlarını ASLA göremez', 'u2',
    $q$select count(*) from public.order_pickup_codes where order_id in ({o1}, {o2}, {o3})$q$, 0);
  perform pg_temp.expect_count('çalışan: işletmesinin puanlarını görür', 'u2',
    $q$select count(*) from public.reviews where order_id in ({o1}, {o2}, {o3})$q$, 1);
  perform pg_temp.expect_count('çalışan: müşteri satırını (adını) göremez', 'u2',
    $q$select count(*) from public.users where id in ({u3}, {u4})$q$, 0);
  perform pg_temp.expect_count('çalışan: paket ekler, kalan_adet = adet olur', 'u2',
    $q$with i as (insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                           teslim_baslangic, teslim_bitis)
                  -- Bugün başlar (business_rpcs: istemci yalnızca bugüne paket açar).
                  values ({bizA}, 'Yeni paket', 100, 40, 4,
                          now(), now() + interval '1 hour')
                  returning kalan_adet)
       select kalan_adet from i$q$, 4);
  perform pg_temp.expect_error('çalışan: insert''te kalan_adet gönderemez', 'u2',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet, kalan_adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizA}, 'x', 100, 40, 4, 1, now() + interval '3 hours', now() + interval '4 hours')$q$, '42501');
  perform pg_temp.expect_error('çalışan: başka işletmeye paket ekleyemez', 'u2',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizB}, 'x', 100, 40, 1, now() + interval '3 hours', now() + interval '4 hours')$q$, '42501');
  perform pg_temp.expect_count('çalışan: paket başlığını günceller', 'u2',
    $q$with u as (update public.bags set baslik = 'Yeni başlık' where id = {bagA} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_error('çalışan: kalan_adet güncelleyemez', 'u2',
    $q$update public.bags set kalan_adet = 5 where id = {bagA}$q$, '42501');
  perform pg_temp.expect_error('çalışan: business_id güncelleyemez', 'u2',
    $q$update public.bags set business_id = {bizB} where id = {bagA}$q$, '42501');
  perform pg_temp.expect_error('çalışan: adet satılanın (3) altına inemez', 'u2',
    $q$update public.bags set adet = 2 where id = {bagA}$q$, '23514');
  perform pg_temp.expect_count('çalışan: adet 6 olunca kalan_adet 3 olur (satılan korunur)', 'u2',
    $q$with u as (update public.bags set adet = 6 where id = {bagA} returning kalan_adet)
       select kalan_adet from u$q$, 3);
  perform pg_temp.expect_count('çalışan: adet = satılan olunca kalan_adet 0 olur', 'u2',
    $q$with u as (update public.bags set adet = 3 where id = {bagA} returning kalan_adet)
       select kalan_adet from u$q$, 0);
  perform pg_temp.expect_error('çalışan: siparişi olan paketi silemez (FK restrict)', 'u2',
    $q$delete from public.bags where id = {bagA}$q$, '23503');
  perform pg_temp.expect_count('çalışan: başka işletmenin paketini göremez (beklemede)', 'u2',
    $q$select count(*) from public.bags where id = {bagB}$q$, 0);

  -- ===== sahip (u1, A) =====
  perform pg_temp.expect_count('sahip: business_private okur', 'u1',
    $q$select count(*) from public.business_private where business_id in ({bizA}, {bizB})$q$, 1);
  perform pg_temp.expect_count('sahip: IBAN günceller', 'u1',
    $q$with u as (update public.business_private set iban = 'TR000000000000000000000009'
                  where business_id = {bizA} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_count('sahip: işletmesinin tüm üyelerini görür', 'u1',
    $q$select count(*) from public.business_members where business_id in ({bizA}, {bizB})$q$, 2);
  perform pg_temp.expect_count('sahip: işletme adını günceller', 'u1',
    $q$with u as (update public.businesses set ad = 'Yeni Ad' where id = {bizA} returning 1)
       select count(*) from u$q$, 1);
  perform pg_temp.expect_error('sahip: durum güncelleyemez', 'u1',
    $q$update public.businesses set durum = 'reddedildi' where id = {bizA}$q$, '42501');
  perform pg_temp.expect_error('sahip: commission_rate güncelleyemez', 'u1',
    $q$update public.businesses set commission_rate = 0 where id = {bizA}$q$, '42501');
  perform pg_temp.expect_error('sahip: free_until güncelleyemez', 'u1',
    $q$update public.businesses set free_until = now() + interval '10 years' where id = {bizA}$q$, '42501');
  perform pg_temp.expect_error('sahip: business_members yazamaz', 'u1',
    $q$insert into public.business_members (user_id, business_id, rol) values ({u4}, {bizA}, 'calisan')$q$, '42501');
  perform pg_temp.expect_count('sahip: işletmesinin siparişlerini görür', 'u1',
    $q$select count(*) from public.orders where id in ({o1}, {o2}, {o3})$q$, 3);
  perform pg_temp.expect_count('sahip: teslim kodlarını ASLA göremez', 'u1',
    $q$select count(*) from public.order_pickup_codes where order_id in ({o1}, {o2}, {o3})$q$, 0);
  perform pg_temp.expect_error('sahip: orders.commission_rate okunamaz (RPC ile gelecek)', 'u1',
    $q$select commission_rate from public.orders where id = {o1}$q$, '42501');

  -- ===== beklemedeki işletmenin sahibi (u5, B) =====
  perform pg_temp.expect_count('beklemede sahip: kendi işletmesini görür', 'u5',
    $q$select count(*) from public.businesses where id = {bizB}$q$, 1);
  perform pg_temp.expect_count('beklemede sahip: kendi paketini görür', 'u5',
    $q$select count(*) from public.bags where id = {bagB}$q$, 1);
  perform pg_temp.expect_error('beklemede sahip: paket ekleyemez', 'u5',
    $q$insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
                                teslim_baslangic, teslim_bitis)
       values ({bizB}, 'x', 100, 40, 1, now() + interval '3 hours', now() + interval '4 hours')$q$, '42501');
  perform pg_temp.expect_count('başka işletme sahibi: A''nın siparişlerini göremez', 'u5',
    $q$select count(*) from public.orders where id in ({o1}, {o2}, {o3})$q$, 0);
  perform pg_temp.expect_count('başka işletme sahibi: A''nın business_private''ını göremez', 'u5',
    $q$select count(*) from public.business_private where business_id = {bizA}$q$, 0);
  perform pg_temp.expect_count('başka işletme sahibi: A''nın paketini güncelleyemez (0 satır)', 'u5',
    $q$with u as (update public.bags set baslik = 'x' where id = {bagA} returning 1)
       select count(*) from u$q$, 0);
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
