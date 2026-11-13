-- =====================================================================
-- account_and_jobs: sunucu tarafı son işler (Aşama 8a).
-- Dart tarafı 8b'de bağlanacak.
--
-- İçerik:
--   pg_cron                          : zamanlanmış işler.
--   private.mark_no_shows            : süresi geçmiş `odendi` → `gelmedi`.
--   private.purge_old_records        : eski pickup_attempts ve cron
--                                      çalışma kayıtları temizliği.
--   handle_user_contact_change       : auth.users telefon/e-posta →
--                                      public.users (trigger).
--   private.account_deletion_blocker : hesap silme ön koşulları (tek
--                                      kural kaynağı).
--   account_deletion_check           : aynı kontrol, Edge Function için
--                                      (yalnızca service_role).
--   private.before_user_delete       : public.users BEFORE DELETE; kontrolü
--                                      silmeyle aynı transaction'da zorlar,
--                                      onaylanmamış tek-sahip işletmeyi siler.
--
-- Hesabı silen: Edge Function `delete-account` (supabase/functions/).
-- Çağıranın JWT'sini doğrular, account_deletion_check'i çağırır, sonra
-- auth admin API ile YALNIZCA o kullanıcıyı siler.
--
-- Hata kodları (SQLSTATE sınıfı "GC" = hesap; GA/GB ile çakışmaz):
--   GC001 oturum yok / JWT geçersiz (yalnızca Edge Function üretir, HTTP 401)
--   GC002 aktif sipariş var, detail {"aktif_siparis": n}
--   GC003 tek sahibi olduğun işletme var, detail {"isletme_sayisi": n}
--   22023 geçersiz parametre (account_deletion_check: kullanıcı id'si boş)
--
-- Silinince ne olur (FK'ler; bu migration'da değişiklik gerekmedi):
--   auth.users            admin API ile silinir (kimlik, oturum, token'lar
--                         auth şemasında cascade)
--   public.users          cascade → ad, telefon, e-posta silinir
--   favorites, business_members   cascade → silinir
--   orders.user_id        SET NULL; sipariş (tutar, komisyon, durum) kalır:
--                         işletmenin hakediş kaydı, kişiyle bağı kopar
--   order_pickup_codes    siparişle kalır (kişisel veri değil)
--   reviews               kalır, anonim (kullanıcı sütunu yok; siparişin
--                         user_id'si null)
--   pickup_attempts.user_id   SET NULL
--   onaylanmamış, siparişsiz, tek sahibi olunan işletme (+ business_private:
--                         yetkili ad, vergi no, IBAN) before_user_delete siler
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. pg_cron (Supabase: pg_catalog şemasına kurulur; işler `cron`
--    şemasında, veritabanı saatiyle = UTC çalışır).
-- ---------------------------------------------------------------------
create extension if not exists pg_cron with schema pg_catalog;

grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

-- ---------------------------------------------------------------------
-- 2. mark_no_shows: teslim bitişi geçmiş aktif rezervasyonları `gelmedi`
--    yapar. Dönüş: güncellenen sipariş sayısı.
--
--    Koşul, okumadaki türetmeyle (my_orders / business_orders
--    gorunen_durum, business_earnings, verify_pickup `suresi_gecti`,
--    cancel_order GA009) birebir aynıdır: durum = odendi ve şimdi ≥
--    teslim_bitis. Bu yüzden iş çalışmadan önce ve sonra her okuma aynı
--    sonucu verir; iş yalnızca türetilmiş durumu tabloya yazar.
--
--    odeme_durumu DEĞİŞMEZ (karar: gelmedi parası işletmeye ödenir):
--      online   → alindi kalır; kazanca gelmedi kalemi olarak girer.
--      teslimde → bekliyor kalır; para hiç alınmadı, kazanç yok.
--    Şemadaki CHECK'ler sağlanır (teslim_zamani null; teslimde: alindi ⇔
--    teslim_edildi; iade yok). kalan_adet geri verilmez (paket bitti).
--
--    İdempotent: ikinci çalıştırma 0 satır günceller. verify_pickup ile
--    yarışmaz: o satırı FOR UPDATE ile kilitler; buradaki UPDATE kilidi
--    bekledikten sonra `durum = 'odendi'` koşulunu yeniden değerlendirir.
-- ---------------------------------------------------------------------
create function private.mark_no_shows()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  update public.orders o
     set durum = 'gelmedi'
    from public.bags bg
   where bg.id = o.bag_id
     and o.durum = 'odendi'
     and now() >= bg.teslim_bitis;

  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

comment on function private.mark_no_shows() is
  'Zamanlanmış iş: durum = odendi ve teslim bitişi geçmiş siparişleri gelmedi yapar '
  '(odeme_durumu değişmez). İdempotent; dönüş güncellenen satır sayısı.';

-- ---------------------------------------------------------------------
-- 3. purge_old_records: günlük temizlik.
--    pickup_attempts : 30 günden eski denemeler. Kilit mantığı yalnızca
--                      son 15 dakikaya bakar; 30 gün itiraz/inceleme için
--                      iz olarak tutulur, sonra silinir (veri azaltma).
--    cron.job_run_details : 7 günden eski çalışma kayıtları (pg_cron
--                      kendisi temizlemez).
-- ---------------------------------------------------------------------
create function private.purge_old_records()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  delete from public.pickup_attempts a
   where a.olusturma_zamani < now() - interval '30 days';

  delete from cron.job_run_details d
   where d.end_time < now() - interval '7 days';
end;
$$;

comment on function private.purge_old_records() is
  'Zamanlanmış iş: 30 günden eski pickup_attempts ve 7 günden eski cron çalışma kayıtlarını siler.';

revoke execute on function private.mark_no_shows()     from public, anon, authenticated;
revoke execute on function private.purge_old_records() from public, anon, authenticated;

-- İşler adla kurulur: aynı adla yeniden çağrı mevcut işi günceller.
-- İşi kuran rol (postgres) çalıştırır. Zamanlar UTC.
--   gelmedi-isaretle : 15 dakikada bir.
--   gunluk-temizlik  : her gün 00:30 UTC = 03:30 Türkiye.
select cron.schedule('gelmedi-isaretle', '*/15 * * * *', 'select private.mark_no_shows()');
select cron.schedule('gunluk-temizlik',  '30 0 * * *',   'select private.purge_old_records()');

-- ---------------------------------------------------------------------
-- 4. auth.users → public.users senkronu (telefon / e-posta).
--    Supabase Auth `phone` ve `email` sütunlarını yalnızca değişiklik
--    doğrulandıktan (SMS kodu / e-posta bağlantısı) sonra yazar; buraya
--    doğrulanmış değer gelir. `ad` senkronlanmaz (istemci public.users'ta
--    günceller). Telefon auth'taki biçimle ('+' olmadan) saklanır.
-- ---------------------------------------------------------------------
create function public.handle_user_contact_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.users u
     set email   = new.email,
         telefon = new.phone
   where u.id = new.id;
  return new;
end;
$$;

revoke execute on function public.handle_user_contact_change() from public, anon, authenticated;

create trigger on_auth_user_contact_changed
  after update of email, phone on auth.users
  for each row
  when (old.email is distinct from new.email or old.phone is distinct from new.phone)
  execute function public.handle_user_contact_change();

-- Tek seferlik hizalama: trigger'dan önce oluşmuş sapmalar.
update public.users u
   set email   = a.email,
       telefon = a.phone
  from auth.users a
 where a.id = u.id
   and (u.email is distinct from a.email or u.telefon is distinct from a.phone);

comment on table public.users is
  'Uygulama kullanıcısı. Satır auth.users insert trigger''ı (handle_new_user) ile oluşur; '
  'e-posta/telefon auth.users''taki değişiklikle senkronlanır (handle_user_contact_change).';

-- ---------------------------------------------------------------------
-- 5. Hesap silme ön koşulları
--
--   account_deletion_blocker (private): tek kural kaynağı.
--     GC002 aktif sipariş: durum = odendi ve teslim bitişi geçmemiş
--           (okumada "gelmedi" görünen sipariş engellemez). Müşteri önce
--           teslim almalı ya da iptal etmeli.
--     GC003 tek sahip: kullanıcı işletmenin `sahip`i, başka sahip yok VE
--           işletme onaylı ya da (durumu ne olursa olsun) siparişi var.
--           Böyle bir işletme sahipsiz kalamaz: önce kapatılmalı /
--           devredilmeli (RPC'si henüz yok; admin işi).
--   Engellemeyenler: çalışan üyelik, başka sahibi olan işletme,
--   onaylanmamış ve siparişsiz işletme (hesapla birlikte silinir, bkz. 6).
-- ---------------------------------------------------------------------
create function private.account_deletion_blocker(p_user_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  select count(*)::integer
    into v_n
  from public.orders o
  join public.bags bg on bg.id = o.bag_id
  where o.user_id = p_user_id
    and o.durum = 'odendi'
    and now() < bg.teslim_bitis;

  if v_n > 0 then
    raise exception using
      errcode = 'GC002',
      message = 'Aktif siparişin varken hesabını silemezsin.',
      detail  = json_build_object('aktif_siparis', v_n)::text;
  end if;

  select count(*)::integer
    into v_n
  from public.business_members m
  join public.businesses b on b.id = m.business_id
  where m.user_id = p_user_id
    and m.rol = 'sahip'
    and not exists (
      select 1
      from public.business_members m2
      where m2.business_id = m.business_id
        and m2.rol = 'sahip'
        and m2.user_id <> p_user_id
    )
    and (
      b.durum = 'onaylandi'
      or exists (
        select 1
        from public.orders o
        join public.bags bg on bg.id = o.bag_id
        where bg.business_id = b.id
      )
    );

  if v_n > 0 then
    raise exception using
      errcode = 'GC003',
      message = 'Tek sahibi olduğun işletme varken hesabını silemezsin.',
      detail  = json_build_object('isletme_sayisi', v_n)::text;
  end if;
end;
$$;

-- Edge Function'ın (service_role) çağırdığı sarmalayıcı. Kullanıcı id'si
-- parametredir, çünkü service_role isteğinde auth.uid() boştur; id'yi
-- fonksiyon doğrulanmış JWT'den alır. İstemci rolleri ÇAĞIRAMAZ (başkasının
-- sipariş/işletme durumunu yoklayamasınlar).
create function public.account_deletion_check(p_user_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_user_id is null then
    raise exception using errcode = '22023', message = 'Kullanıcı id''si boş olamaz.';
  end if;

  perform private.account_deletion_blocker(p_user_id);
end;
$$;

comment on function public.account_deletion_check(uuid) is
  'Hesap silme ön kontrolü (yalnızca service_role / delete-account Edge Function). '
  'Hatalar GC002 (aktif sipariş), GC003 (tek sahip), 22023.';

revoke execute on function private.account_deletion_blocker(uuid) from public, anon, authenticated;
revoke execute on function public.account_deletion_check(uuid)    from public, anon, authenticated;
grant  execute on function public.account_deletion_check(uuid)    to service_role;

-- ---------------------------------------------------------------------
-- 6. before_user_delete: public.users satırı silinmeden hemen önce
--    (auth.users silinince cascade ile, AYNI transaction'da) çalışır.
--
--    a. Ön koşulları yeniden zorlar. Edge Function'daki kontrol ile silme
--       arasında açılan sipariş ve Dashboard / SQL ile doğrudan silme de
--       buraya takılır: aktif siparişi ya da sahipsiz kalacak işletmesi
--       olan hesap hiçbir yoldan silinemez.
--    b. Kullanıcının tek sahibi olduğu, onaylanmamış (beklemede /
--       reddedildi) işletmeleri siler; business_private (yetkili ad, vergi
--       no, IBAN), üyelikler, paketler cascade ile gider. Siparişi olan
--       işletme (a)'da GC003 ile zaten durdurulmuştur.
--    Sonra FK'ler devreye girer: üyelik/favori silinir, orders.user_id ve
--    pickup_attempts.user_id null olur.
-- ---------------------------------------------------------------------
create function private.before_user_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.account_deletion_blocker(old.id);

  delete from public.businesses b
   where b.durum <> 'onaylandi'
     and exists (
       select 1
       from public.business_members m
       where m.business_id = b.id
         and m.user_id = old.id
         and m.rol = 'sahip'
     )
     and not exists (
       select 1
       from public.business_members m2
       where m2.business_id = b.id
         and m2.rol = 'sahip'
         and m2.user_id <> old.id
     );

  return old;
end;
$$;

revoke execute on function private.before_user_delete() from public, anon, authenticated;

create trigger users_before_delete
  before delete on public.users
  for each row execute function private.before_user_delete();
