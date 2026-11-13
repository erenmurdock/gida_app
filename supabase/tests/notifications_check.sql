-- =====================================================================
-- notifications_check.sql: bildirimlerin veritabanı katmanı (B2a) için
-- kendi kendine yeten kontrol betiği (migration: *_bildirimler.sql).
--
-- Kullanım: `bildirimler` migration'ı push edildikten sonra Supabase SQL
-- Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/notifications_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen account_jobs_check.sql ile aynı: `begin`, test verisini kendisi
--   kurar, her kontrol kendi alt işleminde çalışır ve geri alınır, GEÇTİ/
--   KALDI satırları, en üstte ÖZET, `rollback` (hiçbir iz kalmaz).
-- * Adımlar 'kim:sql'; kim = postgres | servis (service_role) | anon |
--   nosub | u1 … u8.
-- * Saat: günün her saatinde çalışır. İstemcinin açtığı paketlerin
--   başlangıcı now() (her zaman bugün; GB009 geçer), bitişi now() + 3 saat
--   (ertesi güne taşabilir, şema yalnızca bitiş > başlangıç ister).
--   Hatırlatma verisi postgres ile kurulur, tarihe bağlı değildir. now()
--   tüm betikte sabittir (tek transaction).
-- * claim_notifications / enqueue_pickup_reminders veritabanındaki GERÇEK
--   satırlara da dokunabilir (rollback ile geri alınır); bu yüzden sayımlar
--   yalnızca test satırlarına bakar. SKIP LOCKED'ın iki bağlantı arasındaki
--   davranışı burada sınanamaz (tek oturum).
--
-- Kullanıcılar (hepsinin token'ı var, u6 hariç):
--   u1 bizA (onaylı, "Moda Fırını") sahibi
--   u2 bizA çalışanı; bizA'yı bildirim açık favorilemiş → paket bildirimi ALMAZ
--   u3 müşteri; bizA favori, bildirim açık → ALIR; hatırlatma siparişleri
--   u4 müşteri; bizA favori, bildirim KAPALI; ayar satırı var (hesap silme)
--   u5 müşteri; bizA favori açık ama ayarda paket_cikti ve
--      teslim_hatirlatma KAPALI
--   u6 müşteri; bizA favori açık, token YOK
--   u7 müşteri; bizP favori açık
--   u8 bizP (BEKLEMEDE) sahibi
-- Hatırlatma paketleri (bizA, postgres ile): b28 başlangıç now()+28 dk,
--   b40 now()+40 dk, bPast now()−5 dk. Siparişler: oE u3 b28 erken (2 saat
--   önce) → 1; oL u3 b28 geç (1 dk önce; sınır now()−2 dk); oC iptal; oT teslim edildi;
--   o40 b40; oP bPast; oS u5 (ayar kapalı); oN u6 (token yok) → hepsi 0.
-- Kuyruk satırları (postgres ile): q1 u3 bekliyor; qExp u3 süresi dolmuş;
--   qNt u6 (token yok); q4 u4; qOld 31 günlük; qNew yeni.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',    'a5000000-0000-4000-8000-000000000001'),
  ('u2',    'a5000000-0000-4000-8000-000000000002'),
  ('u3',    'a5000000-0000-4000-8000-000000000003'),
  ('u4',    'a5000000-0000-4000-8000-000000000004'),
  ('u5',    'a5000000-0000-4000-8000-000000000005'),
  ('u6',    'a5000000-0000-4000-8000-000000000006'),
  ('u7',    'a5000000-0000-4000-8000-000000000007'),
  ('u8',    'a5000000-0000-4000-8000-000000000008'),
  ('bizA',  'b5000000-0000-4000-8000-00000000000a'),
  ('bizP',  'b5000000-0000-4000-8000-0000000000b0'),
  ('b28',   'c5000000-0000-4000-8000-000000000028'),
  ('b40',   'c5000000-0000-4000-8000-000000000040'),
  ('bPast', 'c5000000-0000-4000-8000-0000000000aa'),
  ('oE',    'd5000000-0000-4000-8000-0000000000e1'),
  ('oL',    'd5000000-0000-4000-8000-0000000000e2'),
  ('oC',    'd5000000-0000-4000-8000-0000000000e3'),
  ('oT',    'd5000000-0000-4000-8000-0000000000e4'),
  ('o40',   'd5000000-0000-4000-8000-0000000000e5'),
  ('oP',    'd5000000-0000-4000-8000-0000000000e6'),
  ('oS',    'd5000000-0000-4000-8000-0000000000e7'),
  ('oN',    'd5000000-0000-4000-8000-0000000000e8'),
  ('q1',    'e5000000-0000-4000-8000-000000000001'),
  ('qExp',  'e5000000-0000-4000-8000-000000000002'),
  ('qNt',   'e5000000-0000-4000-8000-000000000003'),
  ('q4',    'e5000000-0000-4000-8000-000000000004'),
  ('qOld',  'e5000000-0000-4000-8000-000000000005'),
  ('qNew',  'e5000000-0000-4000-8000-000000000006');

create temp table rls_results (
  no      serial primary key,
  kontrol text not null,
  sonuc   text not null,
  ayrinti text
);

-- Adımlar arası değer taşımak için (ör. eski kilit_id). Her kontrolün
-- alt işlemiyle birlikte geri alınır.
create temp table ctx (k text primary key, v uuid);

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
    elsif v_kim = 'servis' then
      o_role := o_role || 'service_role'::text;
      o_claims := o_claims || '{"role":"service_role"}'::text;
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
create function pg_temp.expect_seq_error(p_kontrol text, p_adimlar text[], p_sqlstate text)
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
      v_state = returned_sqlstate,
      v_err   = message_text;
  end;

  v_ok := v_err <> '__rls_check_geri_al__'
          and v_state = p_sqlstate
          and v_i = cardinality(v_sql);

  insert into pg_temp.rls_results (kontrol, sonuc, ayrinti) values (
    p_kontrol,
    case when v_ok then 'GEÇTİ' else 'KALDI' end,
    case when v_err = '__rls_check_geri_al__'
         then format('%s hatası bekleniyordu ama adımlar çalıştı', p_sqlstate)
         else format('adım %s → %s: %s', v_i, v_state, v_err) end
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

create function pg_temp.expect_error(p_kontrol text, p_kim text, p_sql text, p_sqlstate text)
returns void
language sql
as $f$
  select pg_temp.expect_seq_error(p_kontrol, array[p_kim || ':' || p_sql], p_sqlstate);
$f$;

-- ---------------------------------------------------------------------
-- Test verisi (postgres rolüyle; RLS, paket kuralları ve bildirim
-- trigger'ı uygulanmaz)
-- ---------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select pg_temp.id(v.ad), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'notif-' || v.ad || '@example.invalid', '{}', json_build_object('ad', v.isim)::jsonb, now(), now()
from (values ('u1', 'Sahip Bir'), ('u2', 'Çalışan İki'), ('u3', 'Deniz Kaya'),
             ('u4', 'Ece Demir'), ('u5', 'Kapalı Beş'), ('u6', 'Tokensız Altı'),
             ('u7', 'Bekleyen Favori'), ('u8', 'Bekleyen Sahip')) v (ad, isim);

insert into public.businesses (id, ad, adres, konum, kategori, durum,
                               commission_rate, onay_zamani, free_until)
values
  (pg_temp.id('bizA'), 'Moda Fırını', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9857)'),
   'firin', 'onaylandi', 0.15, now() - interval '60 days', now() - interval '30 days'),
  (pg_temp.id('bizP'), 'Bekleyen Pastane', 'Moda, Kadıköy',
   extensions.st_geogfromtext('SRID=4326;POINT(29.0250 40.9875)'),
   'pastane', 'beklemede', 0.15, null, null);

insert into public.business_members (user_id, business_id, rol)
values (pg_temp.id('u1'), pg_temp.id('bizA'), 'sahip'),
       (pg_temp.id('u2'), pg_temp.id('bizA'), 'calisan'),
       (pg_temp.id('u8'), pg_temp.id('bizP'), 'sahip');

insert into public.favorites (user_id, business_id, bildirim)
values (pg_temp.id('u2'), pg_temp.id('bizA'), true),
       (pg_temp.id('u3'), pg_temp.id('bizA'), true),
       (pg_temp.id('u4'), pg_temp.id('bizA'), false),
       (pg_temp.id('u5'), pg_temp.id('bizA'), true),
       (pg_temp.id('u6'), pg_temp.id('bizA'), true),
       (pg_temp.id('u7'), pg_temp.id('bizP'), true);

insert into public.notification_settings (user_id, paket_cikti, teslim_hatirlatma)
values (pg_temp.id('u4'), true, true),
       (pg_temp.id('u5'), false, false);

insert into public.device_tokens (user_id, token, platform)
values (pg_temp.id('u1'), 'notif-t1', 'android'),
       (pg_temp.id('u2'), 'notif-t2', 'android'),
       (pg_temp.id('u3'), 'notif-t3', 'ios'),
       (pg_temp.id('u4'), 'notif-t4', 'android'),
       (pg_temp.id('u5'), 'notif-t5', 'android'),
       (pg_temp.id('u7'), 'notif-t7', 'ios');

-- Hatırlatma paketleri (postgres: bildirim trigger'ı çalışmaz).
insert into public.bags (id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet,
                         teslim_baslangic, teslim_bitis)
values
  (pg_temp.id('b28'), pg_temp.id('bizA'), 'H28', '', 150, 60, 10,
   now() + interval '28 minutes', now() + interval '88 minutes'),
  (pg_temp.id('b40'), pg_temp.id('bizA'), 'H40', '', 150, 60, 10,
   now() + interval '40 minutes', now() + interval '100 minutes'),
  (pg_temp.id('bPast'), pg_temp.id('bizA'), 'HPast', '', 150, 60, 10,
   now() - interval '5 minutes', now() + interval '55 minutes');

insert into public.orders (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                           odeme_id, tutar, commission_rate, adet, teslim_zamani, olusturma_zamani)
values
  (pg_temp.id('oE'),  pg_temp.id('b28'),   pg_temp.id('u3'), 'odendi',        'online', 'alindi', 'p-e', 60, 0, 1, null,  now() - interval '2 hours'),
  (pg_temp.id('oL'),  pg_temp.id('b28'),   pg_temp.id('u3'), 'odendi',        'online', 'alindi', 'p-l', 60, 0, 1, null,  now() - interval '1 minute'),
  (pg_temp.id('oC'),  pg_temp.id('b28'),   pg_temp.id('u3'), 'iptal_musteri', 'online', 'alindi', 'p-c', 60, 0, 1, null,  now() - interval '2 hours'),
  (pg_temp.id('oT'),  pg_temp.id('b28'),   pg_temp.id('u3'), 'teslim_edildi', 'online', 'alindi', 'p-t', 60, 0, 1, now(), now() - interval '2 hours'),
  (pg_temp.id('o40'), pg_temp.id('b40'),   pg_temp.id('u3'), 'odendi',        'online', 'alindi', 'p-4', 60, 0, 1, null,  now() - interval '2 hours'),
  (pg_temp.id('oP'),  pg_temp.id('bPast'), pg_temp.id('u3'), 'odendi',        'online', 'alindi', 'p-p', 60, 0, 1, null,  now() - interval '2 hours'),
  (pg_temp.id('oS'),  pg_temp.id('b28'),   pg_temp.id('u5'), 'odendi',        'online', 'alindi', 'p-s', 60, 0, 1, null,  now() - interval '2 hours'),
  (pg_temp.id('oN'),  pg_temp.id('b28'),   pg_temp.id('u6'), 'odendi',        'online', 'alindi', 'p-n', 60, 0, 1, null,  now() - interval '2 hours');

-- Kuyruk satırları.
insert into public.notification_outbox (id, user_id, tur, baslik, govde, veri, tekil_anahtar,
                                        durum, sonraki_deneme, gecerlilik_sonu,
                                        gonderim_zamani, olusturma_zamani)
values
  (pg_temp.id('q1'),   pg_temp.id('u3'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:q1', 'bekliyor',
   now() - interval '1 minute', now() + interval '1 hour', null, now() - interval '1 minute'),
  (pg_temp.id('qExp'), pg_temp.id('u3'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:qExp', 'bekliyor',
   now() - interval '1 minute', now() - interval '1 minute', null, now() - interval '1 hour'),
  (pg_temp.id('qNt'),  pg_temp.id('u6'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:qNt', 'bekliyor',
   now() - interval '1 minute', now() + interval '1 hour', null, now() - interval '1 minute'),
  (pg_temp.id('q4'),   pg_temp.id('u4'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:q4', 'bekliyor',
   now() + interval '1 hour', now() + interval '2 hours', null, now()),
  (pg_temp.id('qOld'), pg_temp.id('u3'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:qOld', 'gonderildi',
   null, now() - interval '30 days', now() - interval '31 days', now() - interval '31 days'),
  (pg_temp.id('qNew'), pg_temp.id('u3'), 'paket_cikti', 'Moda Fırını', 'test',
   '{"tur":"paket_cikti","rota":"/bag/x"}', 'notif-test:qNew', 'gonderildi',
   null, now() - interval '1 day', now() - interval '2 days', now() - interval '2 days');

-- ---------------------------------------------------------------------
-- Kontroller
-- ---------------------------------------------------------------------
do $$
declare
  -- İstemci (sahip u1) bugünün paketini açar; rezerve edilebilir, 59,50 ₺.
  c_paket1   constant text := $g$u1: insert into public.bags (business_id, baslik, normal_fiyat,
       satis_fiyati, adet, teslim_baslangic, teslim_bitis)
       values ({bizA}, 'BP1', 150, 59.5, 3, now(), now() + interval '3 hours')$g$;
  c_paket2   constant text := $g$u1: insert into public.bags (business_id, baslik, normal_fiyat,
       satis_fiyati, adet, teslim_baslangic, teslim_bitis)
       values ({bizA}, 'BP2', 100, 40, 2, now(), now() + interval '2 hours')$g$;
  c_paket_say constant text := $g$postgres: select count(*) from public.notification_outbox q
       where q.tur = 'paket_cikti' and q.tekil_anahtar like 'paket_cikti:%'
         and q.user_id = $g$;
  c_hatirlat constant text := $g$postgres: select private.enqueue_pickup_reminders()$g$;
  c_hat_say  constant text := $g$postgres: select count(*) from public.notification_outbox q
       where q.tekil_anahtar = 'teslim_hatirlatma:' || $g$;
  c_claim    constant text := $g$postgres: select count(*) from public.claim_notifications(1000) j
       where j.id = {q1}$g$;
  c_eski     constant text := $g$postgres: insert into pg_temp.ctx
       select 'eski', j.kilit_id from public.claim_notifications(1000) j where j.id = {q1}$g$;
  c_eski_kilit constant text := $g$(select c.v from pg_temp.ctx c where c.k = 'eski')$g$;
  c_sil      constant text := $g$postgres: delete from auth.users where id = $g$;
begin
  -- ===== yetkiler =====
  perform pg_temp.expect_count('yetki: yedi fonksiyon security definer ve search_path boş', 'postgres',
    $q$select count(*) from pg_proc p
       where ((p.pronamespace = 'public'::regnamespace
               and p.proname in ('register_device_token', 'unregister_device_token',
                                 'claim_notifications', 'complete_notification'))
           or (p.pronamespace = 'private'::regnamespace
               and p.proname in ('enqueue_bag_published', 'enqueue_pickup_reminders',
                                 'purge_old_records')))
         and p.prosecdef and 'search_path=""' = any (p.proconfig)$q$, 7);
  perform pg_temp.expect_count('yetki: hiçbiri anon / PUBLIC''e açık değil', 'postgres',
    $q$select count(*) from pg_proc p
       where ((p.pronamespace = 'public'::regnamespace
               and p.proname in ('register_device_token', 'unregister_device_token',
                                 'claim_notifications', 'complete_notification'))
           or (p.pronamespace = 'private'::regnamespace
               and p.proname in ('enqueue_bag_published', 'enqueue_pickup_reminders',
                                 'purge_old_records', 'format_price', 'format_time_range')))
         and (has_function_privilege('anon', p.oid, 'execute')
              or exists (select 1 from aclexplode(p.proacl) a where a.grantee = 0))$q$, 0);
  perform pg_temp.expect_count('yetki: authenticated yalnızca token RPC''lerini çalıştırır', 'postgres',
    $q$select count(*) from pg_proc p
       where ((p.pronamespace = 'public'::regnamespace
               and p.proname in ('register_device_token', 'unregister_device_token',
                                 'claim_notifications', 'complete_notification'))
           or (p.pronamespace = 'private'::regnamespace
               and p.proname in ('enqueue_bag_published', 'enqueue_pickup_reminders',
                                 'purge_old_records', 'format_price', 'format_time_range')))
         and has_function_privilege('authenticated', p.oid, 'execute')$q$, 2);
  perform pg_temp.expect_count('yetki: service_role postacı RPC''lerini çalıştırır', 'postgres',
    $q$select (has_function_privilege('service_role',
                 'public.claim_notifications(integer, interval)', 'execute')
           and has_function_privilege('service_role',
                 'public.complete_notification(uuid, uuid, public.bildirim_durumu, text, text[])',
                 'execute'))::int$q$, 1);
  perform pg_temp.expect_count('yetki: üç tabloda RLS açık', 'postgres',
    $q$select count(*) from pg_class c
       where c.oid in ('public.device_tokens'::regclass, 'public.notification_settings'::regclass,
                       'public.notification_outbox'::regclass)
         and c.relrowsecurity$q$, 3);
  perform pg_temp.expect_error('yetki: authenticated kuyruğu okuyamaz', 'u3',
    $q$select count(*) from public.notification_outbox$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated kuyruğa yazamaz', 'u3',
    $q$insert into public.notification_outbox (user_id, tur, baslik, govde, veri, tekil_anahtar, gecerlilik_sonu)
       values ({u3}, 'paket_cikti', 'x', 'x', '{"tur":"x","rota":"x"}', 'x', now() + interval '1 hour')$q$, '42501');
  perform pg_temp.expect_error('yetki: anon kuyruğu okuyamaz', 'anon',
    $q$select count(*) from public.notification_outbox$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated device_tokens okuyamaz', 'u3',
    $q$select count(*) from public.device_tokens$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated device_tokens''a yazamaz', 'u3',
    $q$insert into public.device_tokens (user_id, token, platform) values ({u3}, 'x', 'ios')$q$, '42501');
  perform pg_temp.expect_error('yetki: anon device_tokens okuyamaz', 'anon',
    $q$select count(*) from public.device_tokens$q$, '42501');
  perform pg_temp.expect_error('yetki: anon ayarları okuyamaz', 'anon',
    $q$select count(*) from public.notification_settings$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated claim_notifications çağıramaz', 'u3',
    $q$select count(*) from public.claim_notifications()$q$, '42501');
  perform pg_temp.expect_error('yetki: anon claim_notifications çağıramaz', 'anon',
    $q$select count(*) from public.claim_notifications()$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated complete_notification çağıramaz', 'u3',
    $q$select public.complete_notification({q1}, {q1}, 'gonderildi')$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated hatırlatma işini çağıramaz', 'u3',
    $q$select private.enqueue_pickup_reminders()$q$, '42501');
  perform pg_temp.expect_count('yetki: service_role claim_notifications çağırır', 'servis',
    $q$select count(*) from public.claim_notifications(1000) j where j.id = {q1}$q$, 1);
  perform pg_temp.expect_count('kurulum: paket çıktı trigger''ı WHEN koşuluyla kurulu', 'postgres',
    $q$select count(*) from pg_trigger t
       where t.tgrelid = 'public.bags'::regclass and t.tgname = 'bags_paket_cikti'
         and not t.tgisinternal and t.tgqual is not null$q$, 1);
  perform pg_temp.expect_count('kurulum: cron işi teslim-hatirlatma 5 dakikada bir ve etkin', 'postgres',
    $q$select count(*) from cron.job j
       where j.active and j.jobname = 'teslim-hatirlatma' and j.schedule = '*/5 * * * *'
         and j.command = 'select private.enqueue_pickup_reminders()'$q$, 1);
  perform pg_temp.expect_count('kurulum: diğer cron işleri yerinde', 'postgres',
    $q$select count(*) from cron.job j
       where j.active and j.jobname in ('gelmedi-isaretle', 'gunluk-temizlik')$q$, 2);

  -- ===== biçim =====
  perform pg_temp.expect_count('biçim: fiyat 60 / 59,50 / 1.250 / 1.250,75 ₺', 'postgres',
    $q$select (private.format_price(60) = '60 ₺'
           and private.format_price(59.5) = '59,50 ₺'
           and private.format_price(1250) = '1.250 ₺'
           and private.format_price(1250.75) = '1.250,75 ₺')::int$q$, 1);
  perform pg_temp.expect_count('biçim: saat aralığı İstanbul saatiyle, en dash', 'postgres',
    $q$select (private.format_time_range('2026-11-13 16:00:00+00', '2026-11-13 17:00:00+00')
               = '19:00–20:00')::int$q$, 1);

  -- ===== cihaz token'ları =====
  perform pg_temp.expect_seq_count('token: kayıt kendi kullanıcısına yazılır', array[
    $q$u3: select public.register_device_token('notif-yeni', 'android')$q$,
    $q$postgres: select count(*) from public.device_tokens t
       where t.token = 'notif-yeni' and t.user_id = {u3} and t.platform = 'android'$q$], 1);
  perform pg_temp.expect_seq_count('token: aynı token başka kullanıcıya taşınır (tek satır)', array[
    $q$u3: select public.register_device_token('notif-t1', 'ios')$q$,
    $q$postgres: select count(*) from public.device_tokens t
       where t.token = 'notif-t1' and t.user_id = {u3} and t.platform = 'ios'$q$], 1);
  perform pg_temp.expect_seq_count('token: taşınınca eski kullanıcıda kalmaz', array[
    $q$u3: select public.register_device_token('notif-t1', 'ios')$q$,
    $q$postgres: select count(*) from public.device_tokens t where t.user_id = {u1}$q$], 0);
  perform pg_temp.expect_seq_count('token: yeniden kayıt son_gorulme''yi tazeler', array[
    $q$postgres: update public.device_tokens set son_gorulme = now() - interval '10 days'
       where token = 'notif-t3'$q$,
    $q$u3: select public.register_device_token('notif-t3', 'ios')$q$,
    $q$postgres: select count(*) from public.device_tokens t
       where t.token = 'notif-t3' and t.son_gorulme = now()$q$], 1);
  perform pg_temp.expect_seq_count('token: kendi token''ını siler', array[
    $q$u3: select public.unregister_device_token('notif-t3')$q$,
    $q$postgres: select count(*) from public.device_tokens t where t.token = 'notif-t3'$q$], 0);
  perform pg_temp.expect_seq_count('token: başkasının token''ını silemez (satır kalır)', array[
    $q$u3: select public.unregister_device_token('notif-t1')$q$,
    $q$postgres: select count(*) from public.device_tokens t
       where t.token = 'notif-t1' and t.user_id = {u1}$q$], 1);
  perform pg_temp.expect_error('token: oturumsuz kayıt → GD001', 'nosub',
    $q$select public.register_device_token('notif-x', 'android')$q$, 'GD001');
  perform pg_temp.expect_error('token: oturumsuz silme → GD001', 'nosub',
    $q$select public.unregister_device_token('notif-x')$q$, 'GD001');
  perform pg_temp.expect_error('token: anon kayıt yapamaz → 42501', 'anon',
    $q$select public.register_device_token('notif-x', 'android')$q$, '42501');
  perform pg_temp.expect_error('token: boş token → 22023', 'u3',
    $q$select public.register_device_token('  ', 'android')$q$, '22023');
  perform pg_temp.expect_error('token: platform boş → 22023', 'u3',
    $q$select public.register_device_token('notif-x', null)$q$, '22023');

  -- ===== ayarlar =====
  perform pg_temp.expect_seq_count('ayar: kendi satırını ekler ve günceller', array[
    $q$u3: insert into public.notification_settings (user_id, paket_cikti) values ({u3}, false)$q$,
    $q$u3: update public.notification_settings set teslim_hatirlatma = false where user_id = {u3}$q$,
    $q$u3: select count(*) from public.notification_settings s
       where not s.paket_cikti and not s.teslim_hatirlatma$q$], 1);
  perform pg_temp.expect_count('ayar: başkasının satırını göremez', 'u3',
    $q$select count(*) from public.notification_settings$q$, 0);
  perform pg_temp.expect_error('ayar: başkası adına ekleyemez', 'u3',
    $q$insert into public.notification_settings (user_id) values ({u6})$q$, '42501');
  perform pg_temp.expect_seq_count('ayar: başkasının satırını güncelleyemez', array[
    $q$u3: update public.notification_settings set paket_cikti = false where user_id = {u4}$q$,
    $q$postgres: select count(*) from public.notification_settings s
       where s.user_id = {u4} and s.paket_cikti$q$], 1);
  perform pg_temp.expect_error('ayar: user_id güncellenemez', 'u4',
    $q$update public.notification_settings set user_id = {u3} where user_id = {u4}$q$, '42501');

  -- ===== paket çıktı =====
  perform pg_temp.expect_seq_count('paket çıktı: bildirimi açık favoriye 1 satır', array[c_paket1,
    c_paket_say || '{u3}'], 1);
  perform pg_temp.expect_seq_count('paket çıktı: başlık, gövde, rota, geçerlilik doğru', array[c_paket1,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.user_id = {u3} and q.tur = 'paket_cikti' and q.tekil_anahtar like 'paket_cikti:%'
         and q.baslik = 'Moda Fırını'
         and q.govde = 'Sürpriz paket açtı · 59,50 ₺ · '
                       || private.format_time_range(now(), now() + interval '3 hours')
         and q.veri ->> 'tur' = 'paket_cikti'
         and q.veri ->> 'rota' = '/bag/' || (select b.id from public.bags b where b.baslik = 'BP1')::text
         and q.veri ->> 'business_id' = {bizA}::text
         and q.gecerlilik_sonu = now() + interval '2 hours 30 minutes'
         and q.durum = 'bekliyor' and q.deneme_sayisi = 0
         and q.tekil_anahtar = 'paket_cikti:' || {u3}::text || ':' || {bizA}::text || ':'
                               || (select b.tarih from public.bags b where b.baslik = 'BP1')::text$q$], 1);
  perform pg_temp.expect_seq_count('paket çıktı: toplam tek alıcı (u3)', array[c_paket1,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.tekil_anahtar like 'paket_cikti:%'
         and q.user_id in ({u1}, {u2}, {u3}, {u4}, {u5}, {u6}, {u7}, {u8})$q$], 1);
  perform pg_temp.expect_seq_count('paket çıktı: işletme çalışanı (favori, bildirim açık) almaz', array[c_paket1,
    c_paket_say || '{u2}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: işletme sahibi almaz', array[c_paket1,
    c_paket_say || '{u1}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: favori bildirimi kapalı olan almaz', array[c_paket1,
    c_paket_say || '{u4}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: ayarda paket_cikti kapalı olan almaz', array[c_paket1,
    c_paket_say || '{u5}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: token''ı olmayan almaz (satır üretilmez)', array[c_paket1,
    c_paket_say || '{u6}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: başka işletmenin favorisi almaz', array[c_paket1,
    c_paket_say || '{u7}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: ayar satırı açıkken de alır', array[
    $q$postgres: insert into public.notification_settings (user_id, paket_cikti) values ({u3}, true)$q$,
    c_paket1, c_paket_say || '{u3}'], 1);
  perform pg_temp.expect_seq_count('paket çıktı: kullanıcı kendi ayarını kapatınca almaz', array[
    $q$u3: insert into public.notification_settings (user_id, paket_cikti) values ({u3}, false)$q$,
    c_paket1, c_paket_say || '{u3}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: aynı gün ikinci paket yeni bildirim üretmez', array[
    c_paket1, c_paket2, c_paket_say || '{u3}'], 1);
  perform pg_temp.expect_seq_count('paket çıktı: güncelleme ve adet ekleme bildirim üretmez', array[
    c_paket1,
    $q$u1: update public.bags set aciklama = 'güncel', adet = 5 where baslik = 'BP1'$q$,
    $q$u1: select public.add_bag_quantity((select b.id from public.bags b where b.baslik = 'BP1'), 2)$q$,
    c_paket_say || '{u3}'], 1);
  perform pg_temp.expect_seq_count('paket çıktı: postgres insert''i (seed) bildirim üretmez', array[
    $q$postgres: insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
       teslim_baslangic, teslim_bitis)
       values ({bizA}, 'BPg', 150, 60, 3, now(), now() + interval '3 hours')$q$,
    c_paket_say || '{u3}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: rezervasyonu kapanmış paket (bitiş < 30 dk) bildirim üretmez', array[
    $q$u1: insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
       teslim_baslangic, teslim_bitis)
       values ({bizA}, 'BPk', 150, 60, 3, now(), now() + interval '20 minutes')$q$,
    c_paket_say || '{u3}'], 0);
  perform pg_temp.expect_seq_error('paket çıktı: onaysız işletme paket açamaz (RLS), bildirim yok', array[
    $q$postgres: update public.businesses set durum = 'beklemede', onay_zamani = null where id = {bizA}$q$,
    c_paket1], '42501');
  perform pg_temp.expect_seq_error('paket çıktı: beklemedeki işletmenin sahibi paket açamaz', array[
    $q$u8: insert into public.bags (business_id, baslik, normal_fiyat, satis_fiyati, adet,
       teslim_baslangic, teslim_bitis)
       values ({bizP}, 'BPp', 150, 60, 3, now(), now() + interval '3 hours')$q$], '42501');
  perform pg_temp.expect_seq_count('paket çıktı: bildirim üretimi hata verirse paket yine açılır', array[
    $q$postgres: alter table public.notification_outbox
       add constraint notif_test_hata check (false) not valid$q$,
    c_paket1,
    $q$postgres: select count(*) from public.bags b where b.baslik = 'BP1'$q$], 1);
  perform pg_temp.expect_seq_count('paket çıktı: hata durumunda kuyruğa satır yazılmaz', array[
    $q$postgres: alter table public.notification_outbox
       add constraint notif_test_hata check (false) not valid$q$,
    c_paket1, c_paket_say || '{u3}'], 0);
  perform pg_temp.expect_seq_count('paket çıktı: üretilen iş postacıya token''la gider', array[c_paket1,
    $q$postgres: select count(*) from public.claim_notifications(1000) j
       where j.user_id = {u3} and j.tur = 'paket_cikti' and j.baslik = 'Moda Fırını'
         and j.veri ? 'bag_id' and j.veri ->> 'rota' like '/bag/%'
         and jsonb_array_length(j.tokenlar) = 1$q$], 1);

  -- ===== teslime 30 dk kaldı =====
  perform pg_temp.expect_seq_count('hatırlatma: erken verilmiş sipariş, başlangıca 28 dk → 1', array[c_hatirlat,
    c_hat_say || '{oE}::text'], 1);
  perform pg_temp.expect_seq_count('hatırlatma: başlık, gövde, rota, geçerlilik doğru', array[c_hatirlat,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.tekil_anahtar = 'teslim_hatirlatma:' || {oE}::text
         and q.user_id = {u3} and q.tur = 'teslim_hatirlatma'
         and q.baslik = 'Teslime 30 dk kaldı'
         and q.govde = 'Moda Fırını · Paketin '
                       || private.format_time_range(now() + interval '28 minutes',
                                                    now() + interval '88 minutes')
                       || ' arasında hazır. Kodun uygulamada.'
         and q.veri ->> 'tur' = 'teslim_hatirlatma'
         and q.veri ->> 'rota' = '/order/' || {oE}::text
         and q.gecerlilik_sonu = now() + interval '28 minutes'$q$], 1);
  perform pg_temp.expect_seq_count('hatırlatma: 30 dk sınırından sonra verilmiş sipariş (1 dk önce; sınır now()−2 dk) → 0', array[c_hatirlat,
    c_hat_say || '{oL}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: başlangıca 40 dk (erken) → 0', array[c_hatirlat,
    c_hat_say || '{o40}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: başlamış paket (geç) → 0', array[c_hatirlat,
    c_hat_say || '{oP}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: iptal edilmiş sipariş → 0', array[c_hatirlat,
    c_hat_say || '{oC}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: teslim edilmiş sipariş → 0', array[c_hatirlat,
    c_hat_say || '{oT}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: ayarı kapalı kullanıcı → 0', array[c_hatirlat,
    c_hat_say || '{oS}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: token''ı olmayan kullanıcı → 0', array[c_hatirlat,
    c_hat_say || '{oN}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: hesabı silinmiş (user_id null) sipariş → 0', array[
    $q$postgres: update public.orders set user_id = null where id = {oE}$q$,
    c_hatirlat, c_hat_say || '{oE}::text'], 0);
  perform pg_temp.expect_seq_count('hatırlatma: ikinci çalıştırma yeni satır üretmez (0)', array[c_hatirlat,
    c_hatirlat], 0);
  perform pg_temp.expect_seq_count('hatırlatma: iki çalıştırmadan sonra test siparişlerinde tek satır', array[
    c_hatirlat, c_hatirlat,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.tekil_anahtar in (
         'teslim_hatirlatma:' || {oE}::text, 'teslim_hatirlatma:' || {oL}::text,
         'teslim_hatirlatma:' || {oC}::text, 'teslim_hatirlatma:' || {oT}::text,
         'teslim_hatirlatma:' || {o40}::text, 'teslim_hatirlatma:' || {oP}::text,
         'teslim_hatirlatma:' || {oS}::text, 'teslim_hatirlatma:' || {oN}::text)$q$], 1);

  -- ===== postacı: iş alma =====
  perform pg_temp.expect_count('iş alma: bekleyen iş alınır', 'postgres',
    $q$select count(*) from public.claim_notifications(1000) j where j.id = {q1}$q$, 1);
  perform pg_temp.expect_seq_count('iş alma: alınan iş gonderiliyor, kilitli', array[c_claim,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'gonderiliyor' and q.kilit_id is not null
         and q.kilit_bitis = now() + interval '2 minutes'$q$], 1);
  perform pg_temp.expect_count('iş alma: kullanıcının token listesi döner', 'postgres',
    $q$select count(*) from public.claim_notifications(1000) j
       where j.id = {q1} and jsonb_array_length(j.tokenlar) = 1
         and j.tokenlar -> 0 ->> 'token' = 'notif-t3'
         and j.tokenlar -> 0 ->> 'platform' = 'ios'
         and j.veri ->> 'rota' = '/bag/x'$q$, 1);
  perform pg_temp.expect_seq_count('iş alma: ikinci çalıştırma aynı işi almaz', array[c_claim,
    c_claim], 0);
  perform pg_temp.expect_seq_count('iş alma: kilit süresi dolunca yeniden alınır', array[c_claim,
    $q$postgres: update public.notification_outbox set kilit_bitis = now() - interval '1 second'
       where id = {q1}$q$,
    c_claim], 1);
  perform pg_temp.expect_seq_count('iş alma: henüz zamanı gelmemiş iş alınmaz', array[
    $q$postgres: update public.notification_outbox set sonraki_deneme = now() + interval '1 minute'
       where id = {q1}$q$,
    c_claim], 0);
  perform pg_temp.expect_seq_count('iş alma: süresi dolmuş iş alınmaz, suresi_doldu olur', array[
    $q$postgres: select count(*) from public.claim_notifications(1000) j where j.id = {qExp}$q$,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {qExp} and q.durum = 'suresi_doldu' and q.kilit_id is null$q$], 1);
  perform pg_temp.expect_count('iş alma: süresi dolmuş iş döndürülmez', 'postgres',
    $q$select count(*) from public.claim_notifications(1000) j where j.id = {qExp}$q$, 0);
  perform pg_temp.expect_seq_count('iş alma: token''ı olmayan iş cihaz_yok olur, döndürülmez', array[
    $q$postgres: select count(*) from public.claim_notifications(1000) j where j.id = {qNt}$q$,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {qNt} and q.durum = 'cihaz_yok' and q.kilit_id is null$q$], 1);
  perform pg_temp.expect_count('iş alma: token''sız iş sonuçta yok', 'postgres',
    $q$select count(*) from public.claim_notifications(1000) j where j.id = {qNt}$q$, 0);
  perform pg_temp.expect_seq_count('iş alma: alındıktan sonra token silinen kullanıcı → cihaz_yok', array[
    $q$postgres: delete from public.device_tokens where user_id = {u3}$q$,
    $q$postgres: select count(*) from public.claim_notifications(1000) j where j.id = {q1}$q$,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'cihaz_yok'$q$], 1);
  perform pg_temp.expect_error('iş alma: geçersiz limit → 22023', 'postgres',
    $q$select count(*) from public.claim_notifications(0)$q$, '22023');
  perform pg_temp.expect_error('iş alma: geçersiz kilit süresi → 22023', 'postgres',
    $q$select count(*) from public.claim_notifications(10, interval '2 hours')$q$, '22023');

  -- ===== postacı: sonuç yazma =====
  perform pg_temp.expect_seq_count('sonuç: doğru kilit_id ile gonderildi', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'gonderildi')::int$q$, c_eski_kilit)], 1);
  perform pg_temp.expect_seq_count('sonuç: gonderildi satırı kapanır', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'gonderildi')$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'gonderildi' and q.gonderim_zamani = now()
         and q.kilit_id is null and q.kilit_bitis is null and q.sonraki_deneme is null$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: yanlış kilit_id → false, satır değişmez', array[c_claim,
    $q$postgres: select public.complete_notification({q1}, {q4}, 'gonderildi')::int$q$], 0);
  perform pg_temp.expect_seq_count('sonuç: kilidi düşüp yeniden alınan işte eski kilit_id → false', array[c_eski,
    $q$postgres: update public.notification_outbox set kilit_bitis = now() - interval '1 second'
       where id = {q1}$q$,
    c_claim,
    format($q$postgres: select public.complete_notification({q1}, %s, 'gonderildi')::int$q$, c_eski_kilit)], 0);
  perform pg_temp.expect_seq_count('sonuç: alınmamış işe yazılamaz → false', array[
    $q$postgres: select public.complete_notification({q1}, {q1}, 'gonderildi')::int$q$], 0);
  perform pg_temp.expect_seq_count('sonuç: ikinci yazma → false', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'gonderildi')$q$, c_eski_kilit),
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')::int$q$, c_eski_kilit)], 0);
  perform pg_temp.expect_seq_count('sonuç: hata → 1. deneme, 1 dk sonra yeniden', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata', 'zaman aşımı')$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'hata' and q.deneme_sayisi = 1
         and q.son_hata = 'zaman aşımı' and q.kilit_id is null
         and q.sonraki_deneme = now() + interval '1 minute'$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: 4. hata → 8 dk sonra yeniden', array[
    $q$postgres: update public.notification_outbox set deneme_sayisi = 3 where id = {q1}$q$,
    c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.deneme_sayisi = 4 and q.sonraki_deneme = now() + interval '8 minutes'$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: 5. hata kalıcı (sonraki_deneme null)', array[
    $q$postgres: update public.notification_outbox set deneme_sayisi = 4 where id = {q1}$q$,
    c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'hata' and q.deneme_sayisi = 5 and q.sonraki_deneme is null$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: kalıcı hata bir daha alınmaz', array[
    $q$postgres: update public.notification_outbox set deneme_sayisi = 4 where id = {q1}$q$,
    c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')$q$, c_eski_kilit),
    c_claim], 0);
  perform pg_temp.expect_seq_count('sonuç: hatalı iş zamanı gelince yeniden alınır', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')$q$, c_eski_kilit),
    $q$postgres: update public.notification_outbox set sonraki_deneme = now() - interval '1 second'
       where id = {q1}$q$,
    c_claim], 1);
  perform pg_temp.expect_seq_count('sonuç: hatalı işin süresi dolarsa suresi_doldu olur', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'hata')$q$, c_eski_kilit),
    $q$postgres: update public.notification_outbox set gecerlilik_sonu = now() - interval '1 second'
       where id = {q1}$q$,
    c_claim,
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'suresi_doldu'$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: cihaz_yok ve suresi_doldu son durumdur', array[c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'cihaz_yok')$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.notification_outbox q
       where q.id = {q1} and q.durum = 'cihaz_yok' and q.sonraki_deneme is null and q.kilit_id is null$q$], 1);
  perform pg_temp.expect_seq_count('sonuç: geçersiz token''lar yalnızca o kullanıcıdan silinir', array[
    $q$postgres: insert into public.device_tokens (user_id, token, platform)
       values ({u3}, 'notif-t3b', 'android')$q$,
    c_eski,
    format($q$postgres: select public.complete_notification({q1}, %s, 'gonderildi', null,
       array['notif-t3', 'notif-t1'])$q$, c_eski_kilit),
    $q$postgres: select count(*) from public.device_tokens t
       where t.token in ('notif-t3', 'notif-t3b', 'notif-t1')$q$], 2);
  perform pg_temp.expect_error('sonuç: bekliyor/gonderiliyor sonuç olarak verilemez → 22023', 'postgres',
    $q$select public.complete_notification({q1}, {q1}, 'gonderiliyor')$q$, '22023');
  perform pg_temp.expect_error('sonuç: boş kilit_id → 22023', 'postgres',
    $q$select public.complete_notification({q1}, null, 'gonderildi')$q$, '22023');
  perform pg_temp.expect_count('sonuç: service_role complete_notification çağırır', 'servis',
    $q$select public.complete_notification({q1}, {q1}, 'gonderildi')::int$q$, 0);

  -- ===== temizlik =====
  perform pg_temp.expect_seq_count('temizlik: 30 günden eski kuyruk satırı silinir, yenisi kalır', array[
    $q$postgres: select private.purge_old_records()$q$,
    $q$postgres: select count(*) from public.notification_outbox q where q.id in ({qOld}, {qNew})$q$], 1);
  perform pg_temp.expect_seq_count('temizlik: 90 gündür görülmeyen token silinir, yenisi kalır', array[
    $q$postgres: insert into public.device_tokens (user_id, token, platform, son_gorulme)
       values ({u3}, 'notif-eski', 'android', now() - interval '91 days'),
              ({u3}, 'notif-89', 'android', now() - interval '89 days')$q$,
    $q$postgres: select private.purge_old_records()$q$,
    $q$postgres: select count(*) from public.device_tokens t
       where t.token in ('notif-eski', 'notif-89', 'notif-t3')$q$], 2);

  -- ===== hesap silme =====
  perform pg_temp.expect_count('silme: önce u4''ün token, ayar ve kuyruk satırı var', 'postgres',
    $q$select (select count(*) from public.device_tokens where user_id = {u4})
            + (select count(*) from public.notification_settings where user_id = {u4})
            + (select count(*) from public.notification_outbox where user_id = {u4})$q$, 3);
  perform pg_temp.expect_seq_count('silme: hesap silinince token, ayar ve kuyruk cascade ile gider', array[
    c_sil || '{u4}',
    $q$postgres: select (select count(*) from public.device_tokens where user_id = {u4})
            + (select count(*) from public.notification_settings where user_id = {u4})
            + (select count(*) from public.notification_outbox where user_id = {u4})$q$], 0);
  perform pg_temp.expect_seq_count('silme: başkalarının satırları kalır', array[c_sil || '{u4}',
    $q$postgres: select count(*) from public.device_tokens where user_id = {u3}$q$], 1);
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
