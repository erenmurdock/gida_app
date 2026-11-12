-- =====================================================================
-- order_rpcs: sipariş YAZMA RPC'leri ve müşterinin sipariş okuması
-- (Aşama 6a). verify_pickup ve işletme tarafı Aşama 7'de.
--
-- İçerik:
--   orders.adet        : yeni sütun (1 sipariş = 1 ödeme, 1 teslim kodu,
--                        1–2 paket; istemcideki Order.quantity).
--   create_order       : security definer; rezervasyon + stok + kod, tek
--                        transaction.
--   cancel_order       : security definer; müşteri iptali, stok iadesi.
--   order_listing (tip): my_orders dönüş şekli.
--   my_orders          : security definer; müşterinin KENDİ siparişleri
--                        (paket, işletme, teslim kodu, puan, türetilmiş
--                        gorunen_durum).
--
-- Puan verme için RPC YOK: reviews_insert_own politikası (kendi
-- `teslim_edildi` siparişi, sütun yetkisi order_id + puan) ve
-- reviews.order_id unique yeterli. İstemci hata eşlemesi:
--   23505 (unique) → AlreadyRatedException
--   42501 (RLS)    → OrderNotRateableException (teslim edilmemiş / başkasının)
--   23514 (CHECK)  → puan 1..5 dışı (istemci zaten ArgumentError atar)
--
-- Hata kodları (SQLSTATE, sınıf "GA" = uygulamaya özel; PostgREST bunları
-- HTTP 400 ile `code` alanında döndürür). `detail` gerektiğinde JSON:
--   GA001 oturum yok                          → (giriş ekranı / genel hata)
--   GA002 paket yok                           → BagNotFoundException
--   GA003 işletme onaylı değil                → BagNotFoundException
--   GA004 rezervasyon kapalı (bugünün paketi
--         değil ya da şimdi ≥ bitiş − 30 dk) → ReservationClosedException
--   GA005 tükendi, detail {"kalan_adet": n}   → SoldOutException(remaining: n)
--   GA006 günlük sınır,
--         detail {"onceki_adet": n}           → LimitExceededException(alreadyOrdered: n)
--   GA007 ödeme bilgisi eksik/geçersiz        → (programlama hatası; genel hata)
--   GA008 sipariş yok (ya da başkasının)      → OrderNotFoundException
--   GA009 sipariş aktif değil                 → OrderNotActiveException
--   GA010 ücretsiz iptal süresi doldu         → CancellationClosedException
--   22023 geçersiz adet (1..2 dışı)           → (programlama hatası)
--   42501 anon çağırdı (EXECUTE yok)          → (giriş ekranı)
--
-- Güvenlik notu: create_order online ödemede `p_odeme_id`'ye güvenir
-- (ödeme şimdilik mock). Gerçek iyzico/PayTR entegrasyonunda (2. aşama)
-- ödeme sunucuda doğrulanmalı (paket ayır → sağlayıcı → webhook ile
-- kesinleştir); o zaman create_order'ın EXECUTE'u authenticated'dan
-- alınıp Edge Function'a bırakılacak.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------
-- 1. orders.adet: bir siparişteki paket sayısı. Üst sınır (günde
--    işletme başına 2) iş kuralıdır; create_order zorlar, CHECK değil.
--    Mevcut satırlar 1 olur.
-- ---------------------------------------------------------------------
alter table public.orders
  add column adet smallint not null default 1
    constraint orders_adet_check check (adet > 0);

comment on column public.orders.adet is
  'Siparişteki paket sayısı (tek ödeme, tek teslim kodu). tutar = satış fiyatı × adet.';

-- Gizli değil: müşteri ve işletme üyeleri okur.
grant select (adet) on public.orders to authenticated;

-- ---------------------------------------------------------------------
-- 2. create_order
--
-- Sıra (her adım bir öncekinin başarısına bağlı; hata tüm transaction'ı
-- geri alır):
--   a. oturum (auth.uid())                                     GA001
--   b. parametreler: adet 1..2 (22023); online → odeme_id dolu,
--      teslimde → odeme_id boş (GA007). İstemci girdisi olduğundan
--      kilit ve sorgulardan önce doğrulanır.
--   c. paket var                                               GA002
--   d. işletmesi onaylandi                                     GA003
--   e. paket bugünün (Europe/Istanbul) ve şimdi < bitiş − 30 dk GA004
--   f. günde 2: kullanıcı + işletme + gün (bags.tarih) için
--      transaction advisory kilidi, sonra iptal edilmemiş
--      (odendi, teslim_edildi, gelmedi) siparişlerin adet toplamı
--      + p_adet ≤ 2                                            GA006
--      Kilit, aynı kullanıcının aynı işletmeye eşzamanlı iki isteğini
--      sıraya sokar: ikincisi birincinin commit'ini bekler ve READ
--      COMMITTED'da sayımı yeni snapshot'la yapar.
--   g. stok: UPDATE ... kalan_adet = kalan_adet − p_adet WHERE
--      kalan_adet >= p_adet; satır yoksa                       GA005
--   h. sipariş: tutar = satis_fiyati × adet; commission_rate = şimdi <
--      free_until ise 0, değilse işletmenin oranı (kopya);
--      odeme_durumu online → alindi, teslimde → bekliyor.
--   i. teslim kodu: pgcrypto ile kriptografik rastgele 000000–999999
--      (ret örneklemesi, mod yanlılığı yok). Aynı işletmenin aynı
--      günkü aktif siparişlerinde benzersiz (elle girilen kod tek
--      siparişe denk gelsin; verify_pickup işletme + gün içinde arar).
--
-- Dönüş: sipariş id'si. İstemci tam satırı my_orders(p_order_id) ile
-- okur (tek okuma yolu; kod da oradan gelir).
-- ---------------------------------------------------------------------
create function public.create_order(
  p_bag_id        uuid,
  p_adet          integer default 1,
  p_odeme_yontemi public.odeme_yontemi default 'online',
  p_odeme_id      text default null
)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
  v_bag        record;
  v_onceki     integer;
  v_kalan      integer;
  v_order_id   uuid;
  v_kod        text;
  v_bytes      bytea;
  v_sayi       bigint;
  v_deneme     integer := 0;
begin
  -- a. oturum
  if v_uid is null then
    raise exception using errcode = 'GA001', message = 'Oturum açılmamış.';
  end if;

  -- b. parametreler
  if p_adet is null or p_adet not between 1 and 2 then
    raise exception using
      errcode = '22023',
      message = format('Adet 1 ile 2 arasında olmalı (gelen: %s).', p_adet);
  end if;

  if p_odeme_yontemi is null
     or (p_odeme_yontemi = 'online' and nullif(btrim(p_odeme_id), '') is null)
     or (p_odeme_yontemi = 'teslimde' and p_odeme_id is not null) then
    raise exception using
      errcode = 'GA007',
      message = 'Ödeme bilgisi eksik ya da geçersiz.';
  end if;

  -- c–d. paket ve işletmesi (definer: RLS'ten bağımsız okunur)
  select bg.id, bg.business_id, bg.satis_fiyati, bg.tarih,
         bg.teslim_bitis, b.durum, b.commission_rate, b.free_until
    into v_bag
  from public.bags bg
  join public.businesses b on b.id = bg.business_id
  where bg.id = p_bag_id;

  if not found then
    raise exception using errcode = 'GA002', message = 'Paket bulunamadı.';
  end if;

  if v_bag.durum <> 'onaylandi' then
    raise exception using errcode = 'GA003', message = 'İşletme şu an sipariş almıyor.';
  end if;

  -- e. bugünün paketi ve rezervasyon açık
  if v_bag.tarih <> (now() at time zone 'Europe/Istanbul')::date
     or now() >= v_bag.teslim_bitis - interval '30 minutes' then
    raise exception using errcode = 'GA004', message = 'Bu paketin rezervasyon süresi doldu.';
  end if;

  -- f. günde 2 (kullanıcı + işletme + gün kilidi altında)
  perform pg_advisory_xact_lock(
    hashtextextended(
      format('create_order:%s:%s:%s', v_uid, v_bag.business_id, v_bag.tarih), 0
    )
  );

  select coalesce(sum(o.adet), 0)::integer
    into v_onceki
  from public.orders o
  join public.bags bg on bg.id = o.bag_id
  where o.user_id = v_uid
    and bg.business_id = v_bag.business_id
    and bg.tarih = v_bag.tarih
    and o.durum in ('odendi', 'teslim_edildi', 'gelmedi');

  if v_onceki + p_adet > 2 then
    raise exception using
      errcode = 'GA006',
      message = 'Aynı işletmeden günde en fazla 2 paket alınabilir.',
      detail  = json_build_object('onceki_adet', v_onceki)::text;
  end if;

  -- g. stok (atomik; etkilenen satır kontrolü)
  update public.bags
     set kalan_adet = kalan_adet - p_adet
   where id = p_bag_id
     and kalan_adet >= p_adet;

  if not found then
    select bg.kalan_adet into v_kalan from public.bags bg where bg.id = p_bag_id;
    raise exception using
      errcode = 'GA005',
      message = 'Paket tükendi.',
      detail  = json_build_object('kalan_adet', coalesce(v_kalan, 0))::text;
  end if;

  -- h. sipariş
  insert into public.orders (bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
                             odeme_id, tutar, commission_rate, adet)
  values (
    p_bag_id,
    v_uid,
    'odendi',
    p_odeme_yontemi,
    case p_odeme_yontemi when 'online' then 'alindi' else 'bekliyor' end::public.odeme_durumu,
    case p_odeme_yontemi when 'online' then btrim(p_odeme_id) end,
    (v_bag.satis_fiyati * p_adet)::numeric(10, 2),
    case when v_bag.free_until is not null and now() < v_bag.free_until
         then 0
         else v_bag.commission_rate
    end::numeric(5, 4),
    p_adet
  )
  returning id into v_order_id;

  -- i. teslim kodu: 4 rastgele bayt → 0..2^32−1; 4 294 000 000 ve üstü
  --    atılır (10^6'nın katı olmayan kuyruk), kalan mod 10^6 düzgündür.
  loop
    v_bytes := extensions.gen_random_bytes(4);
    v_sayi := (get_byte(v_bytes, 0)::bigint << 24)
            | (get_byte(v_bytes, 1)::bigint << 16)
            | (get_byte(v_bytes, 2)::bigint << 8)
            |  get_byte(v_bytes, 3)::bigint;
    continue when v_sayi >= 4294000000;

    v_kod := lpad((v_sayi % 1000000)::text, 6, '0');
    v_deneme := v_deneme + 1;

    exit when not exists (
      select 1
      from public.order_pickup_codes c
      join public.orders o  on o.id = c.order_id
      join public.bags bg   on bg.id = o.bag_id
      where c.teslim_kodu = v_kod
        and o.durum = 'odendi'
        and bg.business_id = v_bag.business_id
        and bg.tarih = v_bag.tarih
    );

    if v_deneme >= 20 then
      raise exception using
        errcode = 'XX000',
        message = 'Teslim kodu üretilemedi.';
    end if;
  end loop;

  insert into public.order_pickup_codes (order_id, teslim_kodu)
  values (v_order_id, v_kod);

  return v_order_id;
end;
$$;

comment on function public.create_order(uuid, integer, public.odeme_yontemi, text) is
  'Müşteri siparişi: bugünün paketi, rezervasyon açık, günde 2, atomik stok, '
  'komisyon kopyası, kriptografik 6 haneli kod. Dönüş: sipariş id. Hatalar GA001–GA007.';

revoke execute on function public.create_order(uuid, integer, public.odeme_yontemi, text)
  from public, anon, authenticated;
grant  execute on function public.create_order(uuid, integer, public.odeme_yontemi, text)
  to authenticated;

-- ---------------------------------------------------------------------
-- 3. cancel_order: müşteri iptali.
--   * Yalnızca sipariş sahibi; başkasının siparişi "yok" sayılır (GA008),
--     varlığı sızmaz.
--   * Aktif: durum = odendi VE teslim bitişi geçmemiş (okumada "gelmedi"
--     görünen sipariş iptal edilemez; mock ile aynı)            GA009
--   * Süre: şimdi ≤ teslim_baslangic − 2 saat                   GA010
--   * durum → iptal_musteri; kalan_adet += adet (atomik).
--   * odeme_durumu DEĞİŞMEZ: online'da iade sağlayıcıda onaylanana
--     kadar `alindi` kalır (iade_edildi'yi iade akışı yazacak);
--     teslimde'de `bekliyor` kalır (para hiç alınmadı).
-- Sipariş satırı FOR UPDATE ile kilitlenir: aynı siparişin eşzamanlı iki
-- iptali stoğu iki kez artıramaz (ikincisi GA009 alır).
-- ---------------------------------------------------------------------
create function public.cancel_order(p_order_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_order record;
begin
  if v_uid is null then
    raise exception using errcode = 'GA001', message = 'Oturum açılmamış.';
  end if;

  select o.id, o.bag_id, o.durum, o.adet, bg.teslim_baslangic, bg.teslim_bitis
    into v_order
  from public.orders o
  join public.bags bg on bg.id = o.bag_id
  where o.id = p_order_id
    and o.user_id = v_uid
  for update of o;

  if not found then
    raise exception using errcode = 'GA008', message = 'Sipariş bulunamadı.';
  end if;

  if v_order.durum <> 'odendi' or now() >= v_order.teslim_bitis then
    raise exception using errcode = 'GA009', message = 'Sipariş artık aktif değil.';
  end if;

  if now() > v_order.teslim_baslangic - interval '2 hours' then
    raise exception using errcode = 'GA010', message = 'Ücretsiz iptal süresi doldu.';
  end if;

  update public.orders
     set durum = 'iptal_musteri'
   where id = p_order_id
     and durum = 'odendi';

  if not found then
    raise exception using errcode = 'GA009', message = 'Sipariş artık aktif değil.';
  end if;

  -- set_bag_kalan_adet trigger'ı (yalnızca `adet` güncellenince) çalışmaz;
  -- satılan ≤ adet değişmezi sayesinde kalan_adet + adet ≤ bags.adet.
  update public.bags
     set kalan_adet = kalan_adet + v_order.adet
   where id = v_order.bag_id;

  if not found then
    raise exception using errcode = 'XX000', message = 'Paket stoğu güncellenemedi.';
  end if;
end;
$$;

comment on function public.cancel_order(uuid) is
  'Müşteri iptali (teslim başlangıcından 2 saat öncesine kadar): iptal_musteri, stok iadesi. '
  'odeme_durumu değişmez. Hatalar GA001, GA008–GA010.';

revoke execute on function public.cancel_order(uuid) from public, anon, authenticated;
grant  execute on function public.cancel_order(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 4. my_orders: müşterinin "Siparişlerim" (aktif / geçmiş), sipariş onay
--    ekranı ve puanlama için TEK okuma yolu.
--
--   Neden security definer RPC (invoker görünüm değil): işletme sonradan
--   onaylı olmaktan çıkarsa businesses/bags RLS'i satırı gizler ve
--   müşteri kendi geçmişini kaybeder. Definer fonksiyon RLS'ten bağımsız
--   okur ama yalnızca `o.user_id = auth.uid()` satırlarını ve yalnızca
--   aşağıdaki sütunları döndürür. Gizli sütunlar (orders.commission_rate,
--   odeme_id, user_id; businesses.commission_rate, free_until,
--   onay_zamani; business_private) dönüş tipinde YOK.
--
--   gorunen_durum: durum = odendi ve şimdi ≥ teslim_bitis ise 'gelmedi'
--   (zamanlanmış iş Aşama 8'de tabloyu güncelleyecek; burada yalnızca
--   okuma). `durum` tablodaki değerdir. İstemci gorunen_durum'u kullanır.
--
--   p_order_id : tek sipariş (onay ekranı); null = hepsi.
--   p_aktif    : true = gorunen_durum odendi (Aktif sekmesi), false =
--                diğerleri (Geçmiş), null = hepsi.
--   Sıra: aktifler teslim başlangıcına göre artan, sonra geçmiş
--   olusturma_zamani'na göre azalan (mock ile aynı).
-- ---------------------------------------------------------------------
create type public.order_listing as (
  id               uuid,
  bag_id           uuid,
  business_id      uuid,
  baslik           text,
  isletme_ad       text,
  isletme_adres    text,
  kategori         public.isletme_kategorisi,
  lat              double precision,
  lng              double precision,
  teslim_baslangic timestamptz,
  teslim_bitis     timestamptz,
  tarih            date,
  adet             integer,
  -- Ödenen toplam (sipariş anındaki kopya) ve birim fiyatı (tutar / adet).
  tutar            numeric(10, 2),
  birim_fiyat      numeric(10, 2),
  -- İndirimsiz toplam: paketin GÜNCEL normal_fiyat × adet (kopya değil).
  normal_tutar     numeric(10, 2),
  durum            public.siparis_durumu,
  gorunen_durum    public.siparis_durumu,
  odeme_yontemi    public.odeme_yontemi,
  odeme_durumu     public.odeme_durumu,
  teslim_kodu      text,
  puan             smallint,
  olusturma_zamani timestamptz,
  teslim_zamani    timestamptz
);

create function public.my_orders(
  p_order_id uuid default null,
  p_aktif    boolean default null
)
returns setof public.order_listing
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'GA001', message = 'Oturum açılmamış.';
  end if;

  -- Her sütun public.order_listing'deki tipine açıkça cast edilir.
  return query
  select s.id::uuid,
         s.bag_id::uuid,
         s.business_id::uuid,
         s.baslik::text,
         s.isletme_ad::text,
         s.isletme_adres::text,
         s.kategori::public.isletme_kategorisi,
         s.lat::double precision,
         s.lng::double precision,
         s.teslim_baslangic::timestamptz,
         s.teslim_bitis::timestamptz,
         s.tarih::date,
         s.adet::integer,
         s.tutar::numeric(10, 2),
         s.birim_fiyat::numeric(10, 2),
         s.normal_tutar::numeric(10, 2),
         s.durum::public.siparis_durumu,
         s.gorunen_durum::public.siparis_durumu,
         s.odeme_yontemi::public.odeme_yontemi,
         s.odeme_durumu::public.odeme_durumu,
         s.teslim_kodu::text,
         s.puan::smallint,
         s.olusturma_zamani::timestamptz,
         s.teslim_zamani::timestamptz
  from (
    select o.id,
           o.bag_id,
           bg.business_id,
           bg.baslik,
           b.ad    as isletme_ad,
           b.adres as isletme_adres,
           b.kategori,
           extensions.st_y(b.konum::extensions.geometry) as lat,
           extensions.st_x(b.konum::extensions.geometry) as lng,
           bg.teslim_baslangic,
           bg.teslim_bitis,
           bg.tarih,
           o.adet,
           o.tutar,
           round(o.tutar / o.adet, 2) as birim_fiyat,
           bg.normal_fiyat * o.adet   as normal_tutar,
           o.durum,
           case when o.durum = 'odendi' and now() >= bg.teslim_bitis
                then 'gelmedi'::public.siparis_durumu
                else o.durum
           end as gorunen_durum,
           o.odeme_yontemi,
           o.odeme_durumu,
           c.teslim_kodu,
           r.puan,
           o.olusturma_zamani,
           o.teslim_zamani
    from public.orders o
    join public.bags bg       on bg.id = o.bag_id
    join public.businesses b  on b.id = bg.business_id
    left join public.order_pickup_codes c on c.order_id = o.id
    left join public.reviews r            on r.order_id = o.id
    where o.user_id = v_uid
      and (p_order_id is null or o.id = p_order_id)
  ) s
  where p_aktif is null
     or p_aktif = (s.gorunen_durum = 'odendi')
  order by (s.gorunen_durum <> 'odendi'),
           case when s.gorunen_durum = 'odendi' then s.teslim_baslangic end,
           s.olusturma_zamani desc,
           s.id;
end;
$$;

comment on function public.my_orders(uuid, boolean) is
  'Müşterinin kendi siparişleri: paket + işletme (onay durumundan bağımsız), teslim kodu, puan, '
  'gorunen_durum (odendi + bitiş geçti → gelmedi). Gizli sütun yok. Hata GA001.';

revoke execute on function public.my_orders(uuid, boolean) from public, anon, authenticated;
grant  execute on function public.my_orders(uuid, boolean) to authenticated;
