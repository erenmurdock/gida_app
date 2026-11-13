-- =====================================================================
-- bildirimler: push bildirimlerinin veritabanı katmanı (B2a).
-- Edge Function (postacı, B2b), Dart (B3) ve cron → Edge Function çağrısı
-- bu migration'da YOK.
--
-- İçerik:
--   device_tokens                 : cihaz token'ları (yalnızca RPC ile yazılır)
--   notification_settings         : kullanıcı tercihleri (paket_cikti,
--                                   teslim_hatirlatma); satır yoksa ikisi açık
--   notification_outbox           : gönderim kuyruğu
--   register_device_token /
--   unregister_device_token       : istemci (authenticated) RPC'leri
--   private.enqueue_bag_published : bags AFTER INSERT → "paket çıktı"
--   private.enqueue_pickup_reminders : pg_cron (teslim-hatirlatma) →
--                                   "Teslime 30 dk kaldı"
--   claim_notifications /
--   complete_notification         : postacı RPC'leri (YALNIZCA service_role)
--   private.purge_old_records     : + 30 günlük outbox, 90 günlük token
--
-- Hata kodları (SQLSTATE sınıfı "GD" = bildirim; GA/GB/GC ile çakışmaz):
--   GD001 oturum yok (register/unregister_device_token)
--   22023 geçersiz parametre (token, platform, limit, kilit süresi, sonuç)
--
-- Hesap silme: üç tablo da public.users'a ON DELETE CASCADE; ek kod yok.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Tipler
-- ---------------------------------------------------------------------
create type public.cihaz_platformu as enum ('android', 'ios');

create type public.bildirim_turu as enum ('paket_cikti', 'teslim_hatirlatma');

-- bekliyor     : gönderilecek (sonraki_deneme geldiğinde)
-- gonderiliyor : bir postacı aldı (kilit_bitis'e kadar başkası alamaz)
-- gonderildi   : en az bir cihaza iletildi (son)
-- hata         : son deneme başarısız; sonraki_deneme doluysa yeniden
--                denenir, null ise kalıcı hata (son)
-- suresi_doldu : gecerlilik_sonu geçti, gönderilmedi (son)
-- cihaz_yok    : alındığında kullanıcının token'ı yoktu (son)
create type public.bildirim_durumu as enum (
  'bekliyor', 'gonderiliyor', 'gonderildi', 'hata', 'suresi_doldu', 'cihaz_yok'
);

-- ---------------------------------------------------------------------
-- 2. device_tokens
--    Token (FCM/APNs) cihaza aittir: aynı telefonda hesap değiştirilince
--    satır yeni kullanıcıya taşınır (register_device_token). İstemcinin
--    tabloya hiçbir yetkisi yok: RLS ile başkasına ait token satırı
--    devralınamazdı, taşıma RPC'de yapılır.
-- ---------------------------------------------------------------------
create table public.device_tokens (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references public.users (id) on delete cascade,
  token            text not null unique check (length(token) between 1 and 4096),
  platform         public.cihaz_platformu not null,
  son_gorulme      timestamptz not null default now(),
  olusturma_zamani timestamptz not null default now()
);

create index device_tokens_user_id_idx on public.device_tokens (user_id);
create index device_tokens_son_gorulme_idx on public.device_tokens (son_gorulme);

alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;

comment on table public.device_tokens is
  'Push token''ları. İstemci yetkisi yok; register/unregister_device_token RPC''leri yazar. '
  '90 günden eski son_gorulme purge_old_records ile silinir.';

-- ---------------------------------------------------------------------
-- 3. notification_settings
--    Satır yoksa iki tercih de AÇIK sayılır (üretimde coalesce(x, true)).
--    Favorilerdeki işletme bazlı favorites.bildirim ayrıca geçerlidir.
-- ---------------------------------------------------------------------
create table public.notification_settings (
  user_id           uuid primary key references public.users (id) on delete cascade,
  paket_cikti       boolean not null default true,
  teslim_hatirlatma boolean not null default true,
  olusturma_zamani  timestamptz not null default now()
);

alter table public.notification_settings enable row level security;
revoke all on public.notification_settings from anon, authenticated;

grant select on public.notification_settings to authenticated;
grant insert (user_id, paket_cikti, teslim_hatirlatma)
  on public.notification_settings to authenticated;
grant update (paket_cikti, teslim_hatirlatma)
  on public.notification_settings to authenticated;

create policy notification_settings_select_own on public.notification_settings
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy notification_settings_insert_own on public.notification_settings
  for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy notification_settings_update_own on public.notification_settings
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

comment on table public.notification_settings is
  'Bildirim tercihleri; satır yoksa ikisi de açık. İstemci yalnızca kendi satırını okur/ekler/günceller.';

-- ---------------------------------------------------------------------
-- 4. notification_outbox (kuyruk)
--    tekil_anahtar: aynı bildirim ikinci kez üretilmez (insert ... on
--    conflict do nothing). gecerlilik_sonu'ndan sonra gönderilmez.
--    kilit_bitis / kilit_id: claim_notifications'ın kilidi. Süresi dolan
--    gonderiliyor satırı yeniden alınabilir; complete_notification yalnızca
--    eşleşen kilit_id ile yazar (kilidi düşmüş eski postacı yeni sahibinin
--    sonucunu ezemez). Hiçbir istemci rolünün yetkisi yok.
-- ---------------------------------------------------------------------
create table public.notification_outbox (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references public.users (id) on delete cascade,
  tur              public.bildirim_turu not null,
  baslik           text not null check (length(baslik) between 1 and 200),
  govde            text not null check (length(govde) between 1 and 1000),
  -- En az tur ve uygulamada açılacak rota (/bag/<id> ya da /order/<id>).
  veri             jsonb not null
                     check (jsonb_typeof(veri) = 'object' and veri ? 'tur' and veri ? 'rota'),
  tekil_anahtar    text not null unique,
  durum            public.bildirim_durumu not null default 'bekliyor',
  deneme_sayisi    smallint not null default 0 check (deneme_sayisi >= 0),
  -- null = artık denenmez.
  sonraki_deneme   timestamptz default now(),
  kilit_bitis      timestamptz,
  kilit_id         uuid,
  son_hata         text,
  gecerlilik_sonu  timestamptz not null,
  gonderim_zamani  timestamptz,
  olusturma_zamani timestamptz not null default now(),
  constraint notification_outbox_gonderim_check
    check ((durum = 'gonderildi') = (gonderim_zamani is not null)),
  constraint notification_outbox_kilit_check
    check ((durum = 'gonderiliyor') = (kilit_bitis is not null and kilit_id is not null))
);

create index notification_outbox_alinabilir_idx
  on public.notification_outbox (sonraki_deneme)
  where durum in ('bekliyor', 'hata');
create index notification_outbox_kilit_idx
  on public.notification_outbox (kilit_bitis)
  where durum = 'gonderiliyor';
create index notification_outbox_olusturma_idx
  on public.notification_outbox (olusturma_zamani);
create index notification_outbox_user_id_idx
  on public.notification_outbox (user_id);

alter table public.notification_outbox enable row level security;
revoke all on public.notification_outbox from anon, authenticated;

comment on table public.notification_outbox is
  'Bildirim kuyruğu. İstemci yetkisi yok; postacı (service_role) claim_notifications / '
  'complete_notification ile çalışır. 30 günden eski satırlar purge_old_records ile silinir.';

-- "Teslime 30 dk kaldı" taraması paketlerden başlar.
create index bags_teslim_baslangic_idx on public.bags (teslim_baslangic);

-- ---------------------------------------------------------------------
-- 5. Biçim yardımcıları (Dart core/utils/formatters.dart ile aynı)
--    format_price: 60 → "60 ₺", 59.5 → "59,50 ₺", 1250 → "1.250 ₺".
--    format_time_range: İstanbul saati, en dash: "19:00–20:00".
-- ---------------------------------------------------------------------
create function private.format_price(p_fiyat numeric)
returns text
language sql
immutable
set search_path = ''
as $$
  select translate(
           to_char(p_fiyat, case when p_fiyat = trunc(p_fiyat)
                                 then 'FM999,999,990'
                                 else 'FM999,999,990.00' end),
           ',.', '.,')
         || ' ₺';
$$;

create function private.format_time_range(p_bas timestamptz, p_bit timestamptz)
returns text
language sql
immutable
set search_path = ''
as $$
  select to_char(p_bas at time zone 'Europe/Istanbul', 'HH24:MI')
         || '–'
         || to_char(p_bit at time zone 'Europe/Istanbul', 'HH24:MI');
$$;

revoke execute on function private.format_price(numeric) from public, anon, authenticated;
revoke execute on function private.format_time_range(timestamptz, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 6. Token RPC'leri (authenticated)
-- ---------------------------------------------------------------------
create function public.register_device_token(
  p_token    text,
  p_platform public.cihaz_platformu
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'GD001', message = 'Oturum açık değil.';
  end if;
  if p_token is null or btrim(p_token) = '' or length(p_token) > 4096 then
    raise exception using errcode = '22023', message = 'Geçersiz token.';
  end if;
  if p_platform is null then
    raise exception using errcode = '22023', message = 'Platform boş olamaz.';
  end if;

  -- Token başka kullanıcıdaysa (aynı telefonda hesap değişti) bu kullanıcıya
  -- taşınır; her çağrı son_gorulme'yi tazeler.
  insert into public.device_tokens (user_id, token, platform, son_gorulme)
  values (v_uid, p_token, p_platform, now())
  on conflict (token) do update
    set user_id     = excluded.user_id,
        platform    = excluded.platform,
        son_gorulme = now();
end;
$$;

comment on function public.register_device_token(text, public.cihaz_platformu) is
  'Cihaz token''ını kaydeder/taşır, son_gorulme''yi tazeler. Uygulama her açılışta çağırmalı. '
  'Hatalar: GD001 oturum yok, 22023.';

create function public.unregister_device_token(p_token text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'GD001', message = 'Oturum açık değil.';
  end if;

  -- Yalnızca kendi token'ı; başkasınınki ya da olmayan token sessizce
  -- yok sayılır (varlık sızmaz).
  delete from public.device_tokens t
   where t.token = p_token
     and t.user_id = v_uid;
end;
$$;

comment on function public.unregister_device_token(text) is
  'Kendi cihaz token''ını siler (çıkışta). Başkasınınkine dokunmaz. Hata: GD001 oturum yok.';

revoke execute on function public.register_device_token(text, public.cihaz_platformu)
  from public, anon, authenticated;
revoke execute on function public.unregister_device_token(text)
  from public, anon, authenticated;
grant  execute on function public.register_device_token(text, public.cihaz_platformu)
  to authenticated;
grant  execute on function public.unregister_device_token(text) to authenticated;

-- ---------------------------------------------------------------------
-- 7. "Paket çıktı": bags AFTER INSERT
--
--    Yalnızca istemci insert'lerinde (current_user = authenticated; WHEN
--    koşulu insert eden ifadenin bağlamında değerlendirilir). postgres
--    (seed_dev.sql, kontrol betikleri, security definer RPC'ler) bildirim
--    üretmez. WHEN sayesinde fonksiyon security definer olabilir
--    (favorileri ve ayarları RLS'siz okur, kuyruğa yazar); definer
--    fonksiyonun içinde current_user hep sahip olurdu.
--
--    Koşullar: işletme onaylı; paket rezerve edilebilir (kalan_adet > 0,
--    şimdi < teslim_bitis − 30 dk).
--    Alıcılar: işletmeyi bildirim = true ile favorilemiş, paket_cikti
--    ayarı açık (satır yoksa açık), en az bir cihaz token'ı olan
--    kullanıcılar; işletmenin kendi üyeleri HARİÇ.
--    tekil_anahtar = kullanıcı + işletme + paketin günü: aynı gün ikinci
--    paket yeni bildirim üretmez (UPDATE'te zaten tetiklenmez).
--
--    Gövde exception bloğundadır: bildirim üretimi hata verirse uyarı
--    yazılır, paket insert'i ASLA başarısız olmaz.
-- ---------------------------------------------------------------------
create function private.enqueue_bag_published()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ad    text;
  v_durum public.isletme_durumu;
begin
  begin
    select b.ad, b.durum
      into v_ad, v_durum
    from public.businesses b
    where b.id = new.business_id;

    if v_durum is distinct from 'onaylandi'
       or new.kalan_adet <= 0
       or now() >= new.teslim_bitis - interval '30 minutes' then
      return null;
    end if;

    insert into public.notification_outbox
      (user_id, tur, baslik, govde, veri, tekil_anahtar, gecerlilik_sonu)
    select f.user_id,
           'paket_cikti',
           v_ad,
           'Sürpriz paket açtı · ' || private.format_price(new.satis_fiyati)
             || ' · ' || private.format_time_range(new.teslim_baslangic, new.teslim_bitis),
           jsonb_build_object(
             'tur',         'paket_cikti',
             'rota',        '/bag/' || new.id::text,
             'bag_id',      new.id,
             'business_id', new.business_id),
           'paket_cikti:' || f.user_id::text || ':' || new.business_id::text
             || ':' || new.tarih::text,
           new.teslim_bitis - interval '30 minutes'
    from public.favorites f
    left join public.notification_settings s on s.user_id = f.user_id
    where f.business_id = new.business_id
      and f.bildirim
      and coalesce(s.paket_cikti, true)
      and not exists (
        select 1
        from public.business_members m
        where m.business_id = new.business_id
          and m.user_id = f.user_id
      )
      and exists (
        select 1
        from public.device_tokens t
        where t.user_id = f.user_id
      )
    on conflict (tekil_anahtar) do nothing;
  exception when others then
    raise warning 'Paket çıktı bildirimi üretilemedi (paket %): % [%]',
      new.id, sqlerrm, sqlstate;
  end;

  return null;
end;
$$;

revoke execute on function private.enqueue_bag_published() from public, anon, authenticated;

create trigger bags_paket_cikti
  after insert on public.bags
  for each row
  when (current_user = 'authenticated')
  execute function private.enqueue_bag_published();

-- ---------------------------------------------------------------------
-- 8. "Teslime 30 dk kaldı" (pg_cron: teslim-hatirlatma, 5 dakikada bir)
--
--    Koşul: durum = odendi, user_id dolu, şimdi ∈ [başlangıç − 30 dk,
--    başlangıç), sipariş başlangıç − 30 dk'dan ÖNCE verilmiş (geç
--    sipariş hatırlatılmaz), teslim_hatirlatma ayarı açık (satır yoksa
--    açık), en az bir cihaz token'ı var. tekil_anahtar sipariş id'si:
--    sipariş başına bir kez. gecerlilik_sonu = teslim başlangıcı.
--    İş 5 dakikada bir: hatırlatma başlangıçtan 30–25 dk önce üretilir;
--    kaçan çalıştırma pencere içinde telafi edilir. İdempotent.
--    Dönüş: üretilen satır sayısı.
-- ---------------------------------------------------------------------
create function private.enqueue_pickup_reminders()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  insert into public.notification_outbox
    (user_id, tur, baslik, govde, veri, tekil_anahtar, gecerlilik_sonu)
  select o.user_id,
         'teslim_hatirlatma',
         'Teslime 30 dk kaldı',
         b.ad || ' · Paketin '
           || private.format_time_range(bg.teslim_baslangic, bg.teslim_bitis)
           || ' arasında hazır. Kodun uygulamada.',
         jsonb_build_object(
           'tur',      'teslim_hatirlatma',
           'rota',     '/order/' || o.id::text,
           'order_id', o.id),
         'teslim_hatirlatma:' || o.id::text,
         bg.teslim_baslangic
  from public.bags bg
  join public.orders o on o.bag_id = bg.id
  join public.businesses b on b.id = bg.business_id
  left join public.notification_settings s on s.user_id = o.user_id
  where bg.teslim_baslangic > now()
    and bg.teslim_baslangic <= now() + interval '30 minutes'
    and o.durum = 'odendi'
    and o.user_id is not null
    and o.olusturma_zamani < bg.teslim_baslangic - interval '30 minutes'
    and coalesce(s.teslim_hatirlatma, true)
    and exists (
      select 1
      from public.device_tokens t
      where t.user_id = o.user_id
    )
  on conflict (tekil_anahtar) do nothing;

  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

comment on function private.enqueue_pickup_reminders() is
  'Zamanlanmış iş (teslim-hatirlatma): başlangıcına 30 dk''dan az kalan aktif siparişler için '
  'hatırlatma kuyruğa yazar. İdempotent; dönüş üretilen satır sayısı.';

revoke execute on function private.enqueue_pickup_reminders() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 9. Postacı RPC'leri (YALNIZCA service_role; B2b'deki Edge Function)
-- ---------------------------------------------------------------------
create type public.notification_job as (
  id              uuid,
  kilit_id        uuid,
  user_id         uuid,
  tur             public.bildirim_turu,
  baslik          text,
  govde           text,
  veri            jsonb,
  deneme_sayisi   smallint,
  gecerlilik_sonu timestamptz,
  -- [{"token": "...", "platform": "android"|"ios"}], en son görülen önce.
  tokenlar        jsonb
);

-- claim_notifications: kuyruktan iş alır.
--   1. Süresi dolmuş alınabilirler (gecerlilik_sonu ≤ şimdi) → suresi_doldu.
--   2. Alınabilirler (bekliyor/hata ve sonraki_deneme ≤ şimdi, ya da kilidi
--      düşmüş gonderiliyor) en fazla p_limit satır, FOR UPDATE SKIP LOCKED
--      → gonderiliyor, kilit_bitis = şimdi + p_kilit_suresi, yeni kilit_id.
--      Çakışan iki çalıştırma aynı satırı almaz.
--   3. Alınıp token'ı kalmamış olanlar → cihaz_yok (döndürülmez).
--   Dönüş: alınan işler + kullanıcının token listesi.
create function public.claim_notifications(
  p_limit        integer  default 100,
  p_kilit_suresi interval default interval '2 minutes'
)
returns setof public.notification_job
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_ids uuid[];
begin
  if p_limit is null or p_limit < 1 or p_limit > 1000 then
    raise exception using errcode = '22023', message = 'p_limit 1..1000 olmalı.';
  end if;
  if p_kilit_suresi is null
     or p_kilit_suresi <= interval '0'
     or p_kilit_suresi > interval '1 hour' then
    raise exception using errcode = '22023', message = 'Kilit süresi 0..1 saat olmalı.';
  end if;

  -- 1. Süresi dolanlar.
  with s as (
    select q.id
    from public.notification_outbox q
    where q.gecerlilik_sonu <= now()
      and ((q.durum in ('bekliyor', 'hata') and q.sonraki_deneme is not null)
        or (q.durum = 'gonderiliyor' and q.kilit_bitis < now()))
    for update skip locked
  )
  update public.notification_outbox q
     set durum          = 'suresi_doldu',
         sonraki_deneme = null,
         kilit_bitis    = null,
         kilit_id       = null
    from s
   where q.id = s.id;

  -- 2. Alınabilirler.
  with s as (
    select q.id
    from public.notification_outbox q
    where q.gecerlilik_sonu > now()
      and ((q.durum in ('bekliyor', 'hata') and q.sonraki_deneme <= now())
        or (q.durum = 'gonderiliyor' and q.kilit_bitis < now()))
    order by coalesce(q.sonraki_deneme, q.kilit_bitis), q.olusturma_zamani
    limit p_limit
    for update skip locked
  ),
  u as (
    update public.notification_outbox q
       set durum       = 'gonderiliyor',
           kilit_bitis = now() + p_kilit_suresi,
           kilit_id    = gen_random_uuid()
      from s
     where q.id = s.id
    returning q.id
  )
  select coalesce(array_agg(u.id), '{}') into v_ids from u;

  -- 3. Token'ı kalmamış olanlar.
  update public.notification_outbox q
     set durum          = 'cihaz_yok',
         sonraki_deneme = null,
         kilit_bitis    = null,
         kilit_id       = null
   where q.id = any (v_ids)
     and not exists (
       select 1
       from public.device_tokens t
       where t.user_id = q.user_id
     );

  return query
  select q.id::uuid,
         q.kilit_id::uuid,
         q.user_id::uuid,
         q.tur::public.bildirim_turu,
         q.baslik::text,
         q.govde::text,
         q.veri::jsonb,
         q.deneme_sayisi::smallint,
         q.gecerlilik_sonu::timestamptz,
         (select jsonb_agg(jsonb_build_object('token', t.token, 'platform', t.platform)
                           order by t.son_gorulme desc)
            from public.device_tokens t
           where t.user_id = q.user_id)::jsonb
  from public.notification_outbox q
  where q.id = any (v_ids)
    and q.durum = 'gonderiliyor'
  order by q.olusturma_zamani;
end;
$$;

comment on function public.claim_notifications(integer, interval) is
  'Postacı (service_role): kuyruktan en fazla p_limit iş alır (SKIP LOCKED), gonderiliyor yapar, '
  'token listesiyle döndürür. Süresi dolanları suresi_doldu, token''sızları cihaz_yok yapar.';

-- complete_notification: alınan işin sonucunu yazar.
--   Dönüş false (hiçbir şey yazılmaz): satır yok, kilit_id uyuşmuyor ya da
--   satır artık gonderiliyor değil (kilidi düştü ve başkası aldı/bitirdi).
--   p_sonuc:
--     gonderildi   → gonderim_zamani = şimdi
--     hata         → deneme_sayisi + 1, son_hata; 5'ten az denemede
--                    sonraki_deneme = şimdi + 2^(n−1) dk (1, 2, 4, 8),
--                    5. hatada null (kalıcı hata)
--     cihaz_yok / suresi_doldu → son durum
--   p_gecersiz_tokenlar: sağlayıcının reddettiği (UNREGISTERED vb.) token'lar
--   bu kullanıcının device_tokens'ından silinir.
create function public.complete_notification(
  p_id                uuid,
  p_kilit_id          uuid,
  p_sonuc             public.bildirim_durumu,
  p_hata              text   default null,
  p_gecersiz_tokenlar text[] default null
)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_deneme  integer;
begin
  if p_sonuc is null
     or p_sonuc not in ('gonderildi', 'hata', 'cihaz_yok', 'suresi_doldu') then
    raise exception using errcode = '22023',
      message = 'Sonuç gonderildi, hata, cihaz_yok ya da suresi_doldu olmalı.';
  end if;
  if p_id is null or p_kilit_id is null then
    raise exception using errcode = '22023', message = 'İş ve kilit id''si boş olamaz.';
  end if;

  select q.user_id, q.deneme_sayisi
    into v_user_id, v_deneme
  from public.notification_outbox q
  where q.id = p_id
    and q.kilit_id = p_kilit_id
    and q.durum = 'gonderiliyor'
  for update;

  if not found then
    return false;
  end if;

  if p_gecersiz_tokenlar is not null then
    delete from public.device_tokens t
     where t.user_id = v_user_id
       and t.token = any (p_gecersiz_tokenlar);
  end if;

  if p_sonuc = 'gonderildi' then
    update public.notification_outbox q
       set durum           = 'gonderildi',
           gonderim_zamani = now(),
           sonraki_deneme  = null,
           kilit_bitis     = null,
           kilit_id        = null
     where q.id = p_id;
  elsif p_sonuc = 'hata' then
    v_deneme := v_deneme + 1;
    update public.notification_outbox q
       set durum          = 'hata',
           deneme_sayisi  = v_deneme,
           son_hata       = left(p_hata, 1000),
           sonraki_deneme = case
                              when v_deneme < 5
                              then now() + make_interval(mins => power(2, v_deneme - 1)::integer)
                            end,
           kilit_bitis    = null,
           kilit_id       = null
     where q.id = p_id;
  else
    update public.notification_outbox q
       set durum          = p_sonuc,
           son_hata       = coalesce(left(p_hata, 1000), q.son_hata),
           sonraki_deneme = null,
           kilit_bitis    = null,
           kilit_id       = null
     where q.id = p_id;
  end if;

  return true;
end;
$$;

comment on function public.complete_notification(
  uuid, uuid, public.bildirim_durumu, text, text[]
) is
  'Postacı (service_role): alınan işin sonucunu yazar; kilit_id eşleşmezse false. '
  'Hatada geri çekilmeli yeniden deneme (1, 2, 4, 8 dk; 5. hata kalıcı).';

revoke execute on function public.claim_notifications(integer, interval)
  from public, anon, authenticated;
revoke execute on function public.complete_notification(
  uuid, uuid, public.bildirim_durumu, text, text[]
) from public, anon, authenticated;
grant  execute on function public.claim_notifications(integer, interval) to service_role;
grant  execute on function public.complete_notification(
  uuid, uuid, public.bildirim_durumu, text, text[]
) to service_role;

-- ---------------------------------------------------------------------
-- 10. Temizlik: purge_old_records'a kuyruk ve ölü token eklenir.
--     notification_outbox : 30 günden eski satırlar (durumdan bağımsız;
--                           en uzun ömürlü bildirim bile o güne bitmiştir).
--     device_tokens       : son_gorulme 90 günden eski (ölü token).
--                           Uygulama her açılışta register_device_token
--                           çağırır (son_gorulme tazelenir; B3).
-- ---------------------------------------------------------------------
create or replace function private.purge_old_records()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  delete from public.pickup_attempts a
   where a.olusturma_zamani < now() - interval '30 days';

  delete from public.notification_outbox q
   where q.olusturma_zamani < now() - interval '30 days';

  delete from public.device_tokens t
   where t.son_gorulme < now() - interval '90 days';

  delete from cron.job_run_details d
   where d.end_time < now() - interval '7 days';
end;
$$;

comment on function private.purge_old_records() is
  'Zamanlanmış iş: 30 günden eski pickup_attempts ve notification_outbox, 90 gündür görülmeyen '
  'device_tokens ve 7 günden eski cron çalışma kayıtlarını siler.';

revoke execute on function private.purge_old_records() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 11. Zamanlanmış iş (UTC; aynı adla yeniden çağrı günceller).
-- ---------------------------------------------------------------------
select cron.schedule('teslim-hatirlatma', '*/5 * * * *',
                     'select private.enqueue_pickup_reminders()');
