-- =====================================================================
-- postaci_check.sql: bildirim postacısı tetikleyicisi için kendi kendine
-- yeten kontrol betiği (migration: *_bildirim_postaci.sql).
--
-- Kullanım: `bildirim_postaci` migration'ı push edildikten sonra Supabase
-- SQL Editor'e olduğu gibi yapıştırıp tek seferde çalıştırın (ya da
-- `psql -f supabase/tests/postaci_check.sql`). Postgres rolüyle çalışır.
--
-- * Düzen account_jobs_check.sql ile aynı: `begin`, her kontrol kendi alt
--   işleminde çalışır ve geri alınır, GEÇTİ/KALDI satırları, en üstte
--   ÖZET, `rollback` (hiçbir iz kalmaz).
-- * Vault'taki GERÇEK sırlara DOKUNULMAZ (okunmaz, silinmez, değiştirilmez).
--   Davranış kontrolleri iç fonksiyonu (request_notification_sender)
--   SAHTE değerlerle (https://ornek.invalid, sahte sır) çağırır; dış
--   fonksiyon (trigger_notification_sender) için yalnızca yapısal
--   kontroller yapılır. Betiğin çıktısında gerçek sır ya da adres yoktur.
-- * İstekler pg_net kuyruğuna (net.http_request_queue) yazılır ve işlem
--   geri alınınca gider; hiçbir istek gönderilmez. Kuyruk kontrolleri
--   alt işlemde notification_outbox'ı boşaltır (geri alınır), bu yüzden
--   veritabanındaki gerçek bekleyen işlerden etkilenmez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Yardımcılar (pg_temp: işlemle birlikte yok olur)
-- ---------------------------------------------------------------------
create temp table rls_ids (ad text primary key, id uuid not null);
insert into pg_temp.rls_ids (ad, id) values
  ('u1',   'a5000000-0000-4000-8000-000000000001'),
  ('job1', 'e5000000-0000-4000-8000-0000000000a1');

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
-- Test verisi (postgres rolüyle)
-- ---------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  (pg_temp.id('u1'), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'pst-u1@example.invalid', '{}', '{"ad":"Postaci Bir"}', now(), now());

-- Alınabilir bir iş (durum bekliyor, sonraki_deneme = now()).
insert into public.notification_outbox (id, user_id, tur, baslik, govde, veri,
                                        tekil_anahtar, gecerlilik_sonu)
values (pg_temp.id('job1'), pg_temp.id('u1'), 'paket_cikti', 'Test', 'Test gövdesi',
        '{"tur":"paket_cikti","rota":"/bag/x"}', 'postaci-check:job1',
        now() + interval '2 hours');

do $$
declare
  c_url     constant text := 'https://ornek.invalid';
  c_adres   constant text := 'https://ornek.invalid/functions/v1/send-notifications';
  -- Kuyruktaki isteklerin sayısı (yalnızca bu betiğin sahte adresi).
  c_say     constant text := format($g$postgres: select count(*) from net.http_request_queue
       where url = %L$g$, c_adres);
  c_cagri   constant text := format($g$postgres: select private.request_notification_sender(%L, 'sahte-sir')$g$, c_url);
  -- Kuyruktaki diğer işleri (gerçek) alt işlemde boşaltır; geri alınır.
  c_temiz   constant text := $g$postgres: delete from public.notification_outbox
       where id <> {job1}$g$;
  c_tum_temiz constant text := $g$postgres: delete from public.notification_outbox$g$;
begin
  -- ===== kurulum =====
  perform pg_temp.expect_count('pg_net kurulu', 'postgres',
    $q$select count(*) from pg_extension where extname = 'pg_net'$q$, 1);
  perform pg_temp.expect_count('pg_net: net.http_post var', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'net'::regnamespace and p.proname = 'http_post'$q$, 1);
  perform pg_temp.expect_count('migration kayıtlı (bildirim_postaci)', 'postgres',
    $q$select count(*) from supabase_migrations.schema_migrations where name = 'bildirim_postaci'$q$, 1);
  perform pg_temp.expect_count('vault: iki kayıt adı mevcut (değerleri okunmaz)', 'postgres',
    $q$select count(*) from vault.secrets
       where name in ('bildirim_proje_url', 'bildirim_cron_secret')$q$, 2);

  -- ===== yapı ve yetkiler =====
  perform pg_temp.expect_count('yapı: iki fonksiyon security definer ve search_path boş', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname in ('trigger_notification_sender', 'request_notification_sender')
         and p.prosecdef and 'search_path=""' = any (p.proconfig)$q$, 2);
  perform pg_temp.expect_count('yetki: hiçbiri anon / authenticated / service_role / PUBLIC''e açık değil', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname in ('trigger_notification_sender', 'request_notification_sender')
         and (has_function_privilege('anon', p.oid, 'execute')
              or has_function_privilege('authenticated', p.oid, 'execute')
              or has_function_privilege('service_role', p.oid, 'execute')
              or exists (select 1 from aclexplode(p.proacl) a where a.grantee = 0))$q$, 0);
  perform pg_temp.expect_error('yetki: authenticated dış fonksiyonu çağıramaz', 'u1',
    $q$select private.trigger_notification_sender()$q$, '42501');
  perform pg_temp.expect_error('yetki: authenticated iç fonksiyonu çağıramaz', 'u1',
    $q$select private.request_notification_sender('https://ornek.invalid', 'sahte-sir')$q$, '42501');
  perform pg_temp.expect_error('yetki: anon iç fonksiyonu çağıramaz', 'anon',
    $q$select private.request_notification_sender('https://ornek.invalid', 'sahte-sir')$q$, '42501');
  perform pg_temp.expect_count('yapı: dış fonksiyon Vault''tan okur ve iç fonksiyonu çağırır', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname = 'trigger_notification_sender'
         and p.prosrc like '%vault.decrypted_secrets%'
         and p.prosrc like '%bildirim_proje_url%'
         and p.prosrc like '%bildirim_cron_secret%'
         and p.prosrc like '%private.request_notification_sender(%'$q$, 1);
  perform pg_temp.expect_count('yapı: iç fonksiyon net.http_post çağırır', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname = 'request_notification_sender'
         and p.prosrc like '%net.http_post%'$q$, 1);

  -- ===== cron =====
  perform pg_temp.expect_count('cron: bildirim-gonder etkin, her dakika, komut birebir', 'postgres',
    $q$select count(*) from cron.job j
       where j.jobname = 'bildirim-gonder' and j.active
         and j.schedule = '* * * * *'
         and j.command = 'select private.trigger_notification_sender()'$q$, 1);

  -- ===== sır ve adres yazılı değil =====
  perform pg_temp.expect_count('sır: migration deyimlerinde adres / sır yok', 'postgres',
    $q$select count(*) from supabase_migrations.schema_migrations m
       where m.name = 'bildirim_postaci'
         and array_to_string(m.statements, E'\n') !~* 'https?://|supabase\.co|vault\.create_secret'$q$, 1);
  perform pg_temp.expect_count('sır: fonksiyon gövdelerinde adres / sır yok', 'postgres',
    $q$select count(*) from pg_proc p
       where p.pronamespace = 'private'::regnamespace
         and p.proname in ('trigger_notification_sender', 'request_notification_sender')
         and p.prosrc !~* 'https?://|supabase\.co|vault\.create_secret'$q$, 2);
  perform pg_temp.expect_count('sır: cron komutunda adres / sır yok', 'postgres',
    $q$select count(*) from cron.job j
       where j.jobname = 'bildirim-gonder'
         and j.command !~* 'https?://|supabase\.co|vault\.create_secret'$q$, 1);

  -- ===== davranış: iç fonksiyon, sahte değerlerle =====
  perform pg_temp.expect_seq_count('davranış: önce kuyruk sayacı 0', array[c_say], 0);
  perform pg_temp.expect_seq_count('davranış: alınabilir iş varken 1 istek', array[c_cagri, c_say], 1);
  perform pg_temp.expect_seq_count('davranış: istek POST ve adres tam', array[c_cagri,
    format($g$postgres: select count(*) from net.http_request_queue
       where url = %L and method = 'POST'$g$, c_adres)], 1);
  perform pg_temp.expect_seq_count('davranış: istek başlıklarında sır ve içerik türü doğru', array[c_cagri,
    format($g$postgres: select count(*) from net.http_request_queue
       where url = %L
         and headers ->> 'x-bildirim-secret' = 'sahte-sir'
         and headers ->> 'Content-Type' = 'application/json'$g$, c_adres)], 1);
  perform pg_temp.expect_seq_count('davranış: sır başında/sonunda boşluk varsa kırpılır', array[
    format($g$postgres: select private.request_notification_sender(%L, '  sahte-sir ')$g$, c_url || '/'),
    format($g$postgres: select count(*) from net.http_request_queue
       where url = %L and headers ->> 'x-bildirim-secret' = 'sahte-sir'$g$, c_adres)], 1);
  perform pg_temp.expect_seq_count('davranış: kuyruk boşken 0 istek', array[c_tum_temiz, c_cagri, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: yalnızca gelecekteki denemeli iş (hata) → 0 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'hata', sonraki_deneme = now() + interval '5 minutes' where id = {job1}$g$,
      c_cagri, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: denemesi gelmiş hata işi → 1 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'hata', sonraki_deneme = now() - interval '1 minute' where id = {job1}$g$,
      c_cagri, c_say], 1);
  perform pg_temp.expect_seq_count('davranış: kalıcı hata (sonraki_deneme null) → 0 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'hata', sonraki_deneme = null where id = {job1}$g$,
      c_cagri, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: kilidi düşmüş gonderiliyor → 1 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'gonderiliyor', kilit_bitis = now() - interval '1 minute',
             kilit_id = gen_random_uuid() where id = {job1}$g$,
      c_cagri, c_say], 1);
  perform pg_temp.expect_seq_count('davranış: kilidi sürüyor gonderiliyor → 0 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'gonderiliyor', kilit_bitis = now() + interval '1 minute',
             kilit_id = gen_random_uuid() where id = {job1}$g$,
      c_cagri, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: gönderilmiş iş → 0 istek',
    array[c_temiz,
      $g$postgres: update public.notification_outbox
         set durum = 'gonderildi', gonderim_zamani = now(), sonraki_deneme = null
         where id = {job1}$g$,
      c_cagri, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: p_url null → 0 istek, hata yok', array[
    $g$postgres: select private.request_notification_sender(null, 'sahte-sir')$g$, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: p_url boş → 0 istek, hata yok', array[
    $g$postgres: select private.request_notification_sender('  ', 'sahte-sir')$g$, c_say], 0);
  perform pg_temp.expect_seq_count('davranış: p_secret null → 0 istek, hata yok', array[
    format($g$postgres: select private.request_notification_sender(%L, null)$g$, c_url), c_say], 0);
  perform pg_temp.expect_seq_count('davranış: p_secret boş → 0 istek, hata yok', array[
    format($g$postgres: select private.request_notification_sender(%L, '')$g$, c_url), c_say], 0);
  perform pg_temp.expect_seq_count('davranış: ikisi de null → 0 istek, hata yok', array[
    $g$postgres: select private.request_notification_sender(null, null)$g$, c_say], 0);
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
