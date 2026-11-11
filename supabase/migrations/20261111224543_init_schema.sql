-- =====================================================================
-- init_schema: ilk veritabanı şeması
--
-- Yalnızca tablolar, enum'lar, kısıtlar, indeksler ve iki trigger.
-- RLS her tabloda AÇIK ama hiçbir politika YOK: istemci (anon /
-- authenticated) bu adımda hiçbir satıra erişemez; bu bilinçli.
-- Politikalar ve RPC'ler (create_order, verify_pickup ...) sonraki
-- migration'larda eklenecek.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Uzantılar
-- ---------------------------------------------------------------------
create extension if not exists postgis with schema extensions;

-- ---------------------------------------------------------------------
-- Enum'lar
-- ---------------------------------------------------------------------
create type public.isletme_durumu as enum ('beklemede', 'onaylandi', 'reddedildi');

create type public.uye_rolu as enum ('sahip', 'calisan');

-- Değerler istemcideki BagCategory adlarıyla birebir aynıdır.
create type public.isletme_kategorisi as enum ('firin', 'pastane', 'restoran', 'market', 'kafe');

-- `odendi` = "aktif rezervasyon". Teslimde ödemeli siparişler de
-- `odendi` ile başlar; paranın alınıp alınmadığını `odeme_durumu`
-- söyler, `durum` değil.
create type public.siparis_durumu as enum (
  'odendi', 'teslim_edildi', 'iptal_musteri', 'iptal_isletme', 'gelmedi'
);

create type public.odeme_yontemi as enum ('online', 'teslimde');

create type public.odeme_durumu as enum ('bekliyor', 'alindi', 'iade_edildi');

-- ---------------------------------------------------------------------
-- users: auth.users'ın uygulama tarafı profili. Rol alanı yok; işletme
-- üyeliği business_members'ta, admin yetkisi is_admin'de.
-- ---------------------------------------------------------------------
create table public.users (
  id               uuid primary key references auth.users (id) on delete cascade,
  ad               text,
  telefon          text,
  email            text,
  is_admin         boolean not null default false,
  olusturma_zamani timestamptz not null default now()
);

comment on table public.users is
  'Uygulama kullanıcısı. Satır auth.users insert trigger''ı (handle_new_user) ile oluşur. '
  'E-posta/telefon yalnızca kayıtta kopyalanır; auth tarafındaki değişiklik henüz senkronlanmaz.';

-- ---------------------------------------------------------------------
-- businesses: yalnızca herkese açılabilecek alanlar. Hassas alanlar
-- (yetkili_ad, vergi_no, iban) business_private'tadır, çünkü RLS satır
-- bazlıdır ve sütun gizleyemez. Puan ve değerlendirme sayısı
-- reviews'tan hesaplanır (görünüm / RPC, sonraki adım).
-- ---------------------------------------------------------------------
create table public.businesses (
  id               uuid primary key default gen_random_uuid(),
  ad               text not null check (btrim(ad) <> ''),
  adres            text not null check (btrim(adres) <> ''),
  konum            extensions.geography(Point, 4326) not null,
  kategori         public.isletme_kategorisi not null,
  durum            public.isletme_durumu not null default 'beklemede',
  -- Ücretsiz dönemden sonra uygulanan oran (0.15 = %15). Admin akışı
  -- gelince işletme bazında belirlenecek.
  commission_rate  numeric(5, 4) not null default 0.15
                     check (commission_rate between 0 and 1),
  -- onay_zamani + 1 ay; onay anında (ileride admin RPC'si) yazılır.
  free_until       timestamptz,
  onay_zamani      timestamptz,
  olusturma_zamani timestamptz not null default now(),
  constraint businesses_onay_zamani_check
    check (durum <> 'onaylandi' or onay_zamani is not null)
);

-- ---------------------------------------------------------------------
-- business_private: yalnızca işletme üyelerine açılacak alanlar.
-- ---------------------------------------------------------------------
create table public.business_private (
  business_id      uuid primary key references public.businesses (id) on delete cascade,
  yetkili_ad       text not null check (btrim(yetkili_ad) <> ''),
  -- VKN (10) veya TCKN (11) hane.
  vergi_no         text not null check (vergi_no ~ '^[0-9]{10,11}$'),
  -- Boşluksuz, büyük harfli TR IBAN (istemcideki normalizeIban biçimi).
  iban             text not null check (iban ~ '^TR[0-9]{24}$'),
  olusturma_zamani timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- business_members: kullanıcı ↔ işletme üyeliği.
-- ---------------------------------------------------------------------
create table public.business_members (
  user_id          uuid not null references public.users (id) on delete cascade,
  business_id      uuid not null references public.businesses (id) on delete cascade,
  rol              public.uye_rolu not null,
  olusturma_zamani timestamptz not null default now(),
  primary key (user_id, business_id)
);

-- ---------------------------------------------------------------------
-- favorites: favoriler İŞLETME bazlıdır.
-- ---------------------------------------------------------------------
create table public.favorites (
  user_id          uuid not null references public.users (id) on delete cascade,
  business_id      uuid not null references public.businesses (id) on delete cascade,
  -- İşletmenin paketi çıkınca push gönderilsin mi (push 2. aşamada).
  bildirim         boolean not null default true,
  olusturma_zamani timestamptz not null default now(),
  primary key (user_id, business_id)
);

-- ---------------------------------------------------------------------
-- bags: sürpriz paketler. satılan = adet − kalan_adet.
-- kalan_adet yalnızca RPC içinde atomik UPDATE ile değişir.
-- ---------------------------------------------------------------------
create table public.bags (
  id               uuid primary key default gen_random_uuid(),
  business_id      uuid not null references public.businesses (id) on delete cascade,
  baslik           text not null check (btrim(baslik) <> ''),
  aciklama         text not null default '',
  normal_fiyat     numeric(10, 2) not null check (normal_fiyat > 0),
  satis_fiyati     numeric(10, 2) not null check (satis_fiyati > 0),
  adet             integer not null check (adet > 0),
  kalan_adet       integer not null,
  teslim_baslangic timestamptz not null,
  teslim_bitis     timestamptz not null,
  -- teslim_baslangic'ın Europe/Istanbul günü; set_bag_tarih trigger'ı
  -- her insert/update'te yeniden hesaplar (gönderilen değer ezilir).
  tarih            date not null,
  etiketler        text[] not null default '{}',
  olusturma_zamani timestamptz not null default now(),
  constraint bags_fiyat_check      check (satis_fiyati < normal_fiyat),
  constraint bags_kalan_adet_check check (kalan_adet between 0 and adet),
  constraint bags_teslim_check     check (teslim_bitis > teslim_baslangic)
);

-- ---------------------------------------------------------------------
-- orders
--
-- durum   : siparişin yaşam döngüsü. `odendi` = aktif rezervasyon
--           (teslimde ödemede de). Para alındı anlamına GELMEZ.
-- odeme_durumu: para hareketi. Para ile ilgili her mantık (kazanç,
--           komisyon, iade) `durum`a değil buna bakar.
--   online  : alindi ile başlar; müşteri/işletme iptalinde iade_edildi
--             olabilir; gelmedi'de alindi kalır (iade yok).
--   teslimde: bekliyor ile başlar; teslimde (verify_pickup) alindi olur.
--             İptal/gelmedi'de bekliyor kalır (hiç para alınmadı),
--             iade_edildi olamaz.
-- tutar, commission_rate: sipariş anındaki değerlerin kopyası.
-- user_id: hesap silinince null olur; işletmenin hakediş kaydı kalır,
--           kişiyle bağ kopar (KVKK).
-- ---------------------------------------------------------------------
create table public.orders (
  id               uuid primary key default gen_random_uuid(),
  bag_id           uuid not null references public.bags (id) on delete restrict,
  user_id          uuid references public.users (id) on delete set null,
  durum            public.siparis_durumu not null default 'odendi',
  odeme_yontemi    public.odeme_yontemi not null default 'online',
  -- Varsayılan yok: create_order yönteme göre açıkça yazar.
  odeme_durumu     public.odeme_durumu not null,
  odeme_id         text,
  tutar            numeric(10, 2) not null check (tutar > 0),
  commission_rate  numeric(5, 4) not null check (commission_rate between 0 and 1),
  olusturma_zamani timestamptz not null default now(),
  teslim_zamani    timestamptz,
  constraint orders_teslim_zamani_check
    check ((durum = 'teslim_edildi') = (teslim_zamani is not null)),
  -- Teslim edilen sipariş her iki yöntemde de ödenmiş olmalı.
  constraint orders_teslim_odeme_check
    check (durum <> 'teslim_edildi' or odeme_durumu = 'alindi'),
  -- Teslimde ödeme yalnızca teslimde alınır ve hiç iade edilmez.
  constraint orders_teslimde_odeme_check
    check (
      odeme_yontemi <> 'teslimde'
      or (odeme_durumu = 'alindi') = (durum = 'teslim_edildi')
    ),
  -- Online ödeme bekleyemez (ödeme siparişten önce alınır).
  constraint orders_online_odeme_check
    check (odeme_yontemi <> 'online' or odeme_durumu <> 'bekliyor'),
  -- İade yalnızca iptal edilmiş siparişte olur.
  constraint orders_iade_check
    check (
      odeme_durumu <> 'iade_edildi'
      or durum in ('iptal_musteri', 'iptal_isletme')
    )
);

comment on column public.orders.durum is
  'Yaşam döngüsü. odendi = aktif rezervasyon (teslimde ödemede de); para bilgisi için odeme_durumu.';
comment on column public.orders.odeme_durumu is
  'Para hareketi: bekliyor | alindi | iade_edildi. Kazanç/komisyon/iade mantığı buna bakar.';

-- ---------------------------------------------------------------------
-- order_pickup_codes: 6 haneli teslim kodu ayrı tabloda, çünkü işletme
-- üyeleri sipariş satırını görecek ama kodu ASLA okuyamayacak.
-- Yalnızca sipariş sahibi (politika) ve verify_pickup (security
-- definer) erişecek.
-- ---------------------------------------------------------------------
create table public.order_pickup_codes (
  order_id         uuid primary key references public.orders (id) on delete cascade,
  teslim_kodu      text not null check (teslim_kodu ~ '^[0-9]{6}$'),
  olusturma_zamani timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- reviews: sipariş başına en fazla bir puan.
-- ---------------------------------------------------------------------
create table public.reviews (
  id               uuid primary key default gen_random_uuid(),
  order_id         uuid not null unique references public.orders (id) on delete cascade,
  puan             smallint not null check (puan between 1 and 5),
  -- Yazılı yorum 2. aşamada.
  yorum            text,
  olusturma_zamani timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- İndeksler
-- (PK ve unique kısıtların indeksleri otomatik; burada ek olanlar.)
-- ---------------------------------------------------------------------
-- Yakınlık sorguları (ST_DWithin).
create index businesses_konum_idx on public.businesses using gist (konum);

-- PK user_id ile başlıyor; işletmeden üyelere / takipçilere gitmek için.
create index business_members_business_id_idx on public.business_members (business_id);
create index favorites_business_id_idx on public.favorites (business_id);

-- İşletmenin günlük paketleri.
create index bags_business_id_tarih_idx on public.bags (business_id, tarih);
-- Keşfet / arama: günün satıştaki paketleri.
create index bags_tarih_satista_idx on public.bags (tarih) where kalan_adet > 0;

create index orders_bag_id_idx on public.orders (bag_id);
create index orders_user_id_olusturma_idx on public.orders (user_id, olusturma_zamani desc);
-- Aktif rezervasyonlar: işletme listesi ve "gelmedi" zamanlanmış işi.
create index orders_aktif_bag_id_idx on public.orders (bag_id) where durum = 'odendi';
-- Müşterinin aktif siparişleri ve günde 2 adet kuralı.
create index orders_aktif_user_id_idx on public.orders (user_id) where durum = 'odendi';

-- ---------------------------------------------------------------------
-- Trigger: auth.users → public.users
-- ---------------------------------------------------------------------
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, email, telefon, ad)
  values (
    new.id,
    new.email,
    new.phone,
    nullif(btrim(new.raw_user_meta_data ->> 'ad'), '')
  );
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- Trigger: bags.tarih = teslim_baslangic'ın Türkiye günü.
-- Üretilmiş sütun olamaz: `at time zone` immutable değildir.
-- ---------------------------------------------------------------------
create function public.set_bag_tarih()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.tarih := (new.teslim_baslangic at time zone 'Europe/Istanbul')::date;
  return new;
end;
$$;

revoke execute on function public.set_bag_tarih() from public, anon, authenticated;

create trigger bags_set_tarih
  before insert or update of teslim_baslangic, tarih on public.bags
  for each row execute function public.set_bag_tarih();

-- ---------------------------------------------------------------------
-- Row Level Security: her tabloda açık, politika yok (bilinçli).
-- ---------------------------------------------------------------------
alter table public.users              enable row level security;
alter table public.businesses         enable row level security;
alter table public.business_private   enable row level security;
alter table public.business_members   enable row level security;
alter table public.favorites          enable row level security;
alter table public.bags               enable row level security;
alter table public.orders             enable row level security;
alter table public.order_pickup_codes enable row level security;
alter table public.reviews            enable row level security;
