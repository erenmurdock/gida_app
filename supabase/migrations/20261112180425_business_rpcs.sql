-- =====================================================================
-- business_rpcs: işletme tarafının sunucu kuralları (Aşama 7a).
-- Dart tarafı 7b'de bağlanacak.
--
-- İçerik:
--   private.kisa_ad / iban_gecerli / require_member : yardımcılar.
--   apply_business            : başvuru (businesses + business_private +
--                               business_members, tek transaction).
--   private.approve_business_core / reject_business_core : onay/ret
--                               çekirdeği (yetki kontrolü YOK; istemci
--                               erişemez; SQL Editor betiği bunu çağırır).
--   approve_business / reject_business : users.is_admin sarmalayıcıları.
--   my_businesses             : üyelikler + işletme; gizli alanlar
--                               yalnızca sahibe.
--   business_orders           : işletmenin siparişleri (kısa müşteri adı;
--                               teslim kodu ASLA).
--   business_earnings         : aylık kazanç özeti (yalnızca sahip).
--   business_follower_count   : bildirimi açık takipçi sayısı.
--   bags_business_rules       : paket yazma kuralları (trigger).
--   add_bag_quantity          : atomik adet ekleme.
--   pickup_attempts           : teslim doğrulama denemeleri (kaba kuvvet).
--   verify_pickup             : teslim doğrulama.
--
-- Hata kodları (SQLSTATE sınıfı "GB" = işletme tarafı; GA ile çakışmaz):
--   GB001 oturum yok
--   GB002 işletme yok ya da üyesi değilsin (tek kod: varlık sızmaz)
--   GB003 yalnızca sahip
--   GB004 yalnızca admin
--   GB005 başvuru verisi geçersiz, detail {"alan": "ad|adres|konum|
--         kategori|yetkili_ad|vergi_no|iban"}
--   GB006 başvuru sınırı, detail {"neden": "bekleyen"|"sinir"}
--   GB007 işletme bu geçişe uygun durumda değil
--   GB008 paket: işletme onaylı değil
--   GB009 paket: teslim günü bugün değil / gün değiştirilemez
--   GB010 paket: teslim bitişi şimdiden sonra olmalı (biten paket değişmez)
--   GB011 paket: satış başladı, fiyat ve teslim saatleri değişemez
--   GB012 paket yok (add_bag_quantity)
--   22023 geçersiz parametre
--   42501 anon çağırdı (EXECUTE yok)
--
-- verify_pickup iş sonuçlarını HATA olarak değil dönüş satırının `sonuc`
-- alanında verir (bkz. bölüm 8): RPC tek transaction'dır, `raise` yanlış
-- kod denemesinin kaydını da geri alırdı ve deneme sınırı çalışmazdı.
--
-- Kazanç kuralı (karar): müşteri online ödeyip gelmezse para komisyon
-- düşülerek İŞLETMEYE ödenir. Kazanca odeme_durumu = alindi olan
-- teslim_edildi VE gelmedi siparişleri sayılır (bkz. bölüm 5).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Yardımcılar (private: API'de yayınlanmaz; EXECUTE istemcide yok)
-- ---------------------------------------------------------------------

-- "Deniz Kaya" → "Deniz K.", "Deniz Can Kaya" → "Deniz K.", "Ece" → "Ece",
-- boş/null → null. İşletmeye soyadın tamamı gösterilmez (KVKK). İstemcideki
-- customerShortName ile aynı kural (null'ı istemci "Müşteri" yazar).
create function private.kisa_ad(p_ad text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_kelimeler text[];
  v_n         integer;
begin
  if p_ad is null or btrim(p_ad) = '' then
    return null;
  end if;
  v_kelimeler := regexp_split_to_array(btrim(p_ad), '\s+');
  v_n := cardinality(v_kelimeler);
  if v_n = 1 then
    return v_kelimeler[1];
  end if;
  return v_kelimeler[1] || ' ' || left(v_kelimeler[v_n], 1) || '.';
end;
$$;

-- ISO 13616 mod-97. Girdi normalize edilmiş olmalı (boşluksuz, büyük harf).
-- İlk 4 karakter sona alınır; T = 29, R = 27. Biçim ^TR[0-9]{24}$ değilse
-- false. İstemcideki BusinessValidators.hasValidIbanChecksum karşılığı.
create function private.iban_gecerli(p_iban text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_iban is null or p_iban !~ '^TR[0-9]{24}$' then false
    else (substr(p_iban, 5) || '2927' || substr(p_iban, 3, 2))::numeric % 97 = 1
  end;
$$;

-- Oturumdaki kullanıcının işletmedeki rolü; oturum yoksa GB001, üye
-- değilse (ya da işletme yoksa) GB002.
create function private.require_member(p_business_id uuid)
returns public.uye_rolu
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_rol public.uye_rolu;
begin
  if v_uid is null then
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  select m.rol into v_rol
  from public.business_members m
  where m.user_id = v_uid
    and m.business_id = p_business_id;

  if not found then
    raise exception using errcode = 'GB002', message = 'İşletme bulunamadı.';
  end if;
  return v_rol;
end;
$$;

revoke execute on function private.kisa_ad(text)        from public, anon, authenticated;
revoke execute on function private.iban_gecerli(text)   from public, anon, authenticated;
revoke execute on function private.require_member(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. apply_business: işletme başvurusu.
--
--   * Oturum zorunlu (GB001). Rol sorulmaz: başvuran `sahip` olur.
--   * Doğrulama sunucuda (istemciye güvenilmez): ad/adres/yetkili_ad boş
--     olamaz, konum aralıkta, vergi no 10-11 rakam, IBAN boşluklar silinip
--     büyük harfe çevrilir, ^TR[0-9]{24}$ ve mod-97 (GB005 + alan).
--   * Sınır (kullanıcı advisory kilidi altında, GB006):
--       - "bekleyen": kullanıcının sahip olduğu `beklemede` işletme varsa
--         yeni başvuru alınmaz (aynı anda en fazla 1 bekleyen başvuru);
--       - "sinir"   : son 24 saatte 3 başvuru (ret sonrası tekrar
--         başvuruyla admin kuyruğu doldurulmasın).
--   * businesses (beklemede) + business_private + business_members (sahip)
--     tek transaction'da. Onay admin'den (bölüm 3).
--   Dönüş: işletme id'si (istemci my_businesses(id) ile okur).
-- ---------------------------------------------------------------------
create function public.apply_business(
  p_ad         text,
  p_kategori   public.isletme_kategorisi,
  p_adres      text,
  p_lat        double precision,
  p_lng        double precision,
  p_yetkili_ad text,
  p_vergi_no   text,
  p_iban       text
)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid         uuid := auth.uid();
  v_ad          text := btrim(coalesce(p_ad, ''));
  v_adres       text := btrim(coalesce(p_adres, ''));
  v_yetkili     text := btrim(coalesce(p_yetkili_ad, ''));
  v_vergi       text := btrim(coalesce(p_vergi_no, ''));
  v_iban        text := upper(regexp_replace(coalesce(p_iban, ''), '\s', '', 'g'));
  v_alan        text;
  v_business_id uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  v_alan := case
    when v_ad = '' then 'ad'
    when p_kategori is null then 'kategori'
    when v_adres = '' then 'adres'
    when p_lat is null or p_lng is null
         or p_lat not between -90 and 90
         or p_lng not between -180 and 180 then 'konum'
    when v_yetkili = '' then 'yetkili_ad'
    when v_vergi !~ '^[0-9]{10,11}$' then 'vergi_no'
    when not private.iban_gecerli(v_iban) then 'iban'
  end;

  if v_alan is not null then
    raise exception using
      errcode = 'GB005',
      message = format('Başvuru bilgisi geçersiz: %s.', v_alan),
      detail  = json_build_object('alan', v_alan)::text;
  end if;

  -- Aynı kullanıcının eşzamanlı iki başvurusu sıraya girer.
  perform pg_advisory_xact_lock(
    hashtextextended(format('apply_business:%s', v_uid), 0)
  );

  if exists (
    select 1
    from public.business_members m
    join public.businesses b on b.id = m.business_id
    where m.user_id = v_uid
      and m.rol = 'sahip'
      and b.durum = 'beklemede'
  ) then
    raise exception using
      errcode = 'GB006',
      message = 'Değerlendirilmeyi bekleyen bir başvurun var.',
      detail  = json_build_object('neden', 'bekleyen')::text;
  end if;

  if (
    select count(*)
    from public.business_members m
    join public.businesses b on b.id = m.business_id
    where m.user_id = v_uid
      and m.rol = 'sahip'
      and b.olusturma_zamani > now() - interval '24 hours'
  ) >= 3 then
    raise exception using
      errcode = 'GB006',
      message = 'Bugün çok fazla başvuru yaptın. Daha sonra tekrar dene.',
      detail  = json_build_object('neden', 'sinir')::text;
  end if;

  insert into public.businesses (ad, adres, konum, kategori, durum)
  values (
    v_ad,
    v_adres,
    extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    p_kategori,
    'beklemede'
  )
  returning id into v_business_id;

  insert into public.business_private (business_id, yetkili_ad, vergi_no, iban)
  values (v_business_id, v_yetkili, v_vergi, v_iban);

  insert into public.business_members (user_id, business_id, rol)
  values (v_uid, v_business_id, 'sahip');

  return v_business_id;
end;
$$;

comment on function public.apply_business(
  text, public.isletme_kategorisi, text, double precision, double precision, text, text, text
) is
  'İşletme başvurusu: beklemede işletme + business_private + sahip üyeliği. '
  'Aynı anda 1 bekleyen başvuru, 24 saatte 3 başvuru. Hatalar GB001, GB005, GB006.';

revoke execute on function public.apply_business(
  text, public.isletme_kategorisi, text, double precision, double precision, text, text, text
) from public, anon, authenticated;
grant execute on function public.apply_business(
  text, public.isletme_kategorisi, text, double precision, double precision, text, text, text
) to authenticated;

-- ---------------------------------------------------------------------
-- 3. Onay / ret
--
--   Çekirdek (private.*_core): yetki kontrolü YAPMAZ; değişmezleri korur.
--   EXECUTE hiçbir istemci rolünde yok ve `private` şeması API'de
--   yayınlanmaz. İki çağıran var:
--     a) public.approve_business / reject_business: users.is_admin
--        kontrolünden sonra (ileride admin paneli);
--     b) Supabase SQL Editor (postgres): supabase/admin/isletme_onay.sql.
--   SQL Editor'de auth.uid() boştur. "uid boşsa izin ver" ya da definer
--   fonksiyonda current_user'a bakmak (definer'da hep sahiptir) güvensiz
--   olurdu; bu yüzden yetki sınırı yalnızca GRANT'tir. Çekirdekler bilerek
--   security definer DEĞİL: EXECUTE yanlışlıkla açılsa bile çağıranın
--   yetkisiyle çalışır ve businesses.durum'a yazamaz.
--
--   Onay: beklemede | reddedildi → onaylandi. onay_zamani = şimdi;
--   free_until = onay + 1 ay (Europe/Istanbul takviminde; 31 Oca → 28 Şub);
--   commission_rate verilirse yazılır (0..1), verilmezse mevcut değer
--   (şema varsayılanı 0.15) kalır. Zaten onaylıysa GB007 (ücretsiz dönem
--   sıfırlanmasın).
--   Ret: yalnızca beklemede → reddedildi (GB007). Onaylı işletmeyi askıya
--   alma bu adımda yok. Ret gerekçesi saklanmaz (mock'ta yok).
-- ---------------------------------------------------------------------
create function private.approve_business_core(
  p_business_id     uuid,
  p_commission_rate numeric default null
)
returns void
language plpgsql
volatile
set search_path = ''
as $$
declare
  v_durum public.isletme_durumu;
begin
  if p_commission_rate is not null and p_commission_rate not between 0 and 1 then
    raise exception using
      errcode = '22023',
      message = format('Komisyon oranı 0 ile 1 arasında olmalı (gelen: %s).', p_commission_rate);
  end if;

  select b.durum into v_durum
  from public.businesses b
  where b.id = p_business_id
  for update;

  if not found then
    raise exception using errcode = 'GB002', message = 'İşletme bulunamadı.';
  end if;

  if v_durum = 'onaylandi' then
    raise exception using errcode = 'GB007', message = 'İşletme zaten onaylı.';
  end if;

  update public.businesses
     set durum           = 'onaylandi',
         onay_zamani     = now(),
         free_until      = ((now() at time zone 'Europe/Istanbul') + interval '1 month')
                             at time zone 'Europe/Istanbul',
         commission_rate = coalesce(p_commission_rate, commission_rate)::numeric(5, 4)
   where id = p_business_id;
end;
$$;

create function private.reject_business_core(p_business_id uuid)
returns void
language plpgsql
volatile
set search_path = ''
as $$
declare
  v_durum public.isletme_durumu;
begin
  select b.durum into v_durum
  from public.businesses b
  where b.id = p_business_id
  for update;

  if not found then
    raise exception using errcode = 'GB002', message = 'İşletme bulunamadı.';
  end if;

  if v_durum <> 'beklemede' then
    raise exception using
      errcode = 'GB007',
      message = 'Yalnızca beklemedeki başvuru reddedilebilir.';
  end if;

  update public.businesses
     set durum = 'reddedildi'
   where id = p_business_id;
end;
$$;

revoke execute on function private.approve_business_core(uuid, numeric)
  from public, anon, authenticated;
revoke execute on function private.reject_business_core(uuid)
  from public, anon, authenticated;

create function public.approve_business(
  p_business_id     uuid,
  p_commission_rate numeric default null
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
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  if not exists (select 1 from public.users u where u.id = v_uid and u.is_admin) then
    raise exception using errcode = 'GB004', message = 'Bu işlem için yetkin yok.';
  end if;

  perform private.approve_business_core(p_business_id, p_commission_rate);
end;
$$;

create function public.reject_business(p_business_id uuid)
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
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  if not exists (select 1 from public.users u where u.id = v_uid and u.is_admin) then
    raise exception using errcode = 'GB004', message = 'Bu işlem için yetkin yok.';
  end if;

  perform private.reject_business_core(p_business_id);
end;
$$;

comment on function public.approve_business(uuid, numeric) is
  'Admin: işletmeyi onaylar (onay_zamani, free_until = +1 ay, isteğe bağlı komisyon oranı). '
  'Hatalar GB001, GB002, GB004, GB007, 22023.';
comment on function public.reject_business(uuid) is
  'Admin: beklemedeki başvuruyu reddeder. Hatalar GB001, GB002, GB004, GB007.';

revoke execute on function public.approve_business(uuid, numeric) from public, anon, authenticated;
revoke execute on function public.reject_business(uuid)           from public, anon, authenticated;
grant  execute on function public.approve_business(uuid, numeric) to authenticated;
grant  execute on function public.reject_business(uuid)           to authenticated;

-- ---------------------------------------------------------------------
-- 4. my_businesses: kullanıcının üyesi olduğu işletmeler (her durumda:
--    beklemede / reddedildi dahil) ve rolü. p_business_id verilirse tek
--    işletme; üye olunmayan id boş küme döner (varlık sızmaz).
--
--    Gizli alanlar YALNIZCA sahibe: commission_rate, free_until,
--    onay_zamani, yetkili_ad, vergi_no, iban. Çalışanda hepsi null.
--    Puan business_rating'den (onaysız işletmede 0, 0).
-- ---------------------------------------------------------------------
create type public.my_business_listing as (
  id                   uuid,
  ad                   text,
  adres                text,
  kategori             public.isletme_kategorisi,
  lat                  double precision,
  lng                  double precision,
  durum                public.isletme_durumu,
  rol                  public.uye_rolu,
  puan                 numeric(3, 2),
  degerlendirme_sayisi integer,
  olusturma_zamani     timestamptz,
  -- Yalnızca sahibe (çalışanda null).
  commission_rate      numeric(5, 4),
  free_until           timestamptz,
  onay_zamani          timestamptz,
  yetkili_ad           text,
  vergi_no             text,
  iban                 text
);

create function public.my_businesses(p_business_id uuid default null)
returns setof public.my_business_listing
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  return query
  select b.id::uuid,
         b.ad::text,
         b.adres::text,
         b.kategori::public.isletme_kategorisi,
         extensions.st_y(b.konum::extensions.geometry)::double precision,
         extensions.st_x(b.konum::extensions.geometry)::double precision,
         b.durum::public.isletme_durumu,
         m.rol::public.uye_rolu,
         r.puan::numeric(3, 2),
         r.degerlendirme_sayisi::integer,
         b.olusturma_zamani::timestamptz,
         (case when m.rol = 'sahip' then b.commission_rate end)::numeric(5, 4),
         (case when m.rol = 'sahip' then b.free_until end)::timestamptz,
         (case when m.rol = 'sahip' then b.onay_zamani end)::timestamptz,
         (case when m.rol = 'sahip' then bp.yetkili_ad end)::text,
         (case when m.rol = 'sahip' then bp.vergi_no end)::text,
         (case when m.rol = 'sahip' then bp.iban end)::text
  from public.business_members m
  join public.businesses b on b.id = m.business_id
  left join public.business_private bp on bp.business_id = b.id
  cross join lateral public.business_rating(b.id) r
  where m.user_id = v_uid
    and (p_business_id is null or b.id = p_business_id)
  order by b.olusturma_zamani, b.id;
end;
$$;

comment on function public.my_businesses(uuid) is
  'Kullanıcının üyesi olduğu işletmeler (her durumda) ve rolü. Komisyon, ücretsiz dönem, '
  'yetkili/vergi no/IBAN yalnızca sahibe; çalışanda null. Hata GB001.';

revoke execute on function public.my_businesses(uuid) from public, anon, authenticated;
grant  execute on function public.my_businesses(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 5. business_orders: işletmenin siparişleri (sahip + çalışan).
--
--    Teslim başlangıcı [p_baslangic, p_bitis) aralığındaki siparişler
--    (istemcideki BusinessOrderRepository.getOrders(from, to)); aralık
--    en fazla 92 gün (22023). İptaller dahil; süzme istemcide.
--
--    Müşteriden yalnızca kısa ad (private.kisa_ad): ad boşsa ya da hesap
--    silinmişse null. Teslim kodu, user_id, telefon, e-posta,
--    commission_rate, odeme_id dönüş tipinde YOK.
--    gorunen_durum: my_orders ile aynı (odendi + bitiş geçti → gelmedi).
--    Sıra: teslim başlangıcı, sonra sipariş zamanı.
-- ---------------------------------------------------------------------
create type public.business_order_listing as (
  id               uuid,
  bag_id           uuid,
  baslik           text,
  musteri_ad       text,
  adet             integer,
  tutar            numeric(10, 2),
  birim_fiyat      numeric(10, 2),
  teslim_baslangic timestamptz,
  teslim_bitis     timestamptz,
  tarih            date,
  durum            public.siparis_durumu,
  gorunen_durum    public.siparis_durumu,
  odeme_yontemi    public.odeme_yontemi,
  odeme_durumu     public.odeme_durumu,
  olusturma_zamani timestamptz,
  teslim_zamani    timestamptz
);

create function public.business_orders(
  p_business_id uuid,
  p_baslangic   timestamptz,
  p_bitis       timestamptz
)
returns setof public.business_order_listing
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_member(p_business_id);

  if p_baslangic is null or p_bitis is null
     or p_bitis <= p_baslangic
     or p_bitis - p_baslangic > interval '92 days' then
    raise exception using
      errcode = '22023',
      message = 'Geçersiz tarih aralığı (en fazla 92 gün).';
  end if;

  return query
  select o.id::uuid,
         o.bag_id::uuid,
         bg.baslik::text,
         private.kisa_ad(u.ad)::text,
         o.adet::integer,
         o.tutar::numeric(10, 2),
         round(o.tutar / o.adet, 2)::numeric(10, 2),
         bg.teslim_baslangic::timestamptz,
         bg.teslim_bitis::timestamptz,
         bg.tarih::date,
         o.durum::public.siparis_durumu,
         (case when o.durum = 'odendi' and now() >= bg.teslim_bitis
               then 'gelmedi'::public.siparis_durumu
               else o.durum
          end)::public.siparis_durumu,
         o.odeme_yontemi::public.odeme_yontemi,
         o.odeme_durumu::public.odeme_durumu,
         o.olusturma_zamani::timestamptz,
         o.teslim_zamani::timestamptz
  from public.orders o
  join public.bags bg on bg.id = o.bag_id
  left join public.users u on u.id = o.user_id
  where bg.business_id = p_business_id
    and bg.teslim_baslangic >= p_baslangic
    and bg.teslim_baslangic <  p_bitis
  order by bg.teslim_baslangic, o.olusturma_zamani, o.id;
end;
$$;

comment on function public.business_orders(uuid, timestamptz, timestamptz) is
  'İşletmenin siparişleri (üyeler): paket, adet, tutar, saatler, durum, kısa müşteri adı. '
  'Teslim kodu ve müşteri kimliği dönmez. Hatalar GB001, GB002, 22023.';

revoke execute on function public.business_orders(uuid, timestamptz, timestamptz)
  from public, anon, authenticated;
grant  execute on function public.business_orders(uuid, timestamptz, timestamptz)
  to authenticated;

-- ---------------------------------------------------------------------
-- 6. business_earnings: aylık kazanç özeti. YALNIZCA sahip (GB003).
--
--    Kural (para odeme_durumu'na bakar; yalnızca alindi sayılır):
--      teslim : durum = teslim_edildi (her iki ödeme yöntemi).
--      gelmedi: online ödenmiş ve müşteri gelmemiş; para komisyon
--               düşülerek işletmeye ödenir. durum = gelmedi YA DA
--               (Aşama 8'deki zamanlanmış iş tabloya yazana kadar)
--               türetilmiş gelmedi: durum = odendi ve teslim bitişi
--               geçmiş. Teslimde ödemeli gelmedi'de para alınmadığı için
--               (bekliyor) sayılmaz.
--      Sayılmaz: iptaller (iade edilmiş ya da iadesi bekleyen), bekleyen
--               aktif siparişler.
--    Ay: paketin teslim gününün (bags.tarih, Europe/Istanbul) ayı.
--        p_ay ayın herhangi bir günü olabilir; null = bu ay.
--    net = Σ tutar × (1 − siparişe kopyalanmış commission_rate); ücretsiz
--    dönemde verilen siparişin oranı 0'dır. komisyon = brüt − net.
--    Toplamlar iki kalemin (yuvarlanmış) toplamıdır.
-- ---------------------------------------------------------------------
create type public.business_earnings_summary as (
  ay                     date,
  teslim_siparis_sayisi  integer,
  teslim_paket_adedi     integer,
  teslim_brut            numeric(12, 2),
  teslim_net             numeric(12, 2),
  gelmedi_siparis_sayisi integer,
  gelmedi_paket_adedi    integer,
  gelmedi_brut           numeric(12, 2),
  gelmedi_net            numeric(12, 2),
  brut_tutar             numeric(12, 2),
  komisyon_tutar         numeric(12, 2),
  net_kazanc             numeric(12, 2)
);

create function public.business_earnings(
  p_business_id uuid,
  p_ay          date default null
)
returns public.business_earnings_summary
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_rol public.uye_rolu := private.require_member(p_business_id);
  v_ay  date := date_trunc(
                  'month',
                  coalesce(p_ay, (now() at time zone 'Europe/Istanbul')::date)
                )::date;
  v_res public.business_earnings_summary;
begin
  if v_rol <> 'sahip' then
    raise exception using
      errcode = 'GB003',
      message = 'Kazanç bilgisini yalnızca işletme sahibi görebilir.';
  end if;

  select
    count(*) filter (where s.tur = 'teslim'),
    coalesce(sum(s.adet) filter (where s.tur = 'teslim'), 0),
    coalesce(sum(s.tutar) filter (where s.tur = 'teslim'), 0),
    round(coalesce(sum(s.net) filter (where s.tur = 'teslim'), 0), 2),
    count(*) filter (where s.tur = 'gelmedi'),
    coalesce(sum(s.adet) filter (where s.tur = 'gelmedi'), 0),
    coalesce(sum(s.tutar) filter (where s.tur = 'gelmedi'), 0),
    round(coalesce(sum(s.net) filter (where s.tur = 'gelmedi'), 0), 2)
  into
    v_res.teslim_siparis_sayisi, v_res.teslim_paket_adedi,
    v_res.teslim_brut, v_res.teslim_net,
    v_res.gelmedi_siparis_sayisi, v_res.gelmedi_paket_adedi,
    v_res.gelmedi_brut, v_res.gelmedi_net
  from (
    select o.adet,
           o.tutar,
           o.tutar * (1 - o.commission_rate) as net,
           case
             when o.durum = 'teslim_edildi' then 'teslim'
             when o.odeme_yontemi = 'online'
                  and (o.durum = 'gelmedi'
                       or (o.durum = 'odendi' and now() >= bg.teslim_bitis))
               then 'gelmedi'
           end as tur
    from public.orders o
    join public.bags bg on bg.id = o.bag_id
    where bg.business_id = p_business_id
      and bg.tarih >= v_ay
      and bg.tarih <  (v_ay + interval '1 month')::date
      and o.odeme_durumu = 'alindi'
  ) s
  where s.tur is not null;

  v_res.ay             := v_ay;
  v_res.brut_tutar     := v_res.teslim_brut + v_res.gelmedi_brut;
  v_res.net_kazanc     := v_res.teslim_net + v_res.gelmedi_net;
  v_res.komisyon_tutar := v_res.brut_tutar - v_res.net_kazanc;
  return v_res;
end;
$$;

comment on function public.business_earnings(uuid, date) is
  'Aylık kazanç (yalnızca sahip): odeme_durumu = alindi olan teslim edilen ve online ödenip '
  'gelinmeyen siparişler, komisyon düşülmüş; iki kalem ayrı sütunlarda. '
  'Hatalar GB001, GB002, GB003.';

revoke execute on function public.business_earnings(uuid, date) from public, anon, authenticated;
grant  execute on function public.business_earnings(uuid, date) to authenticated;

-- ---------------------------------------------------------------------
-- 7. business_follower_count: işletmeyi favorileyip bildirimi açık tutan
--    kişi sayısı (yeni paket bildirimi gidecekler). Yalnızca sayı; kimin
--    favorilediği dönmez. Sahip + çalışan.
-- ---------------------------------------------------------------------
create function public.business_follower_count(p_business_id uuid)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_member(p_business_id);

  return (
    select count(*)::integer
    from public.favorites f
    where f.business_id = p_business_id
      and f.bildirim
  );
end;
$$;

comment on function public.business_follower_count(uuid) is
  'Bildirimi açık takipçi sayısı (üyeler). Hatalar GB001, GB002.';

revoke execute on function public.business_follower_count(uuid) from public, anon, authenticated;
grant  execute on function public.business_follower_count(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 8. Paket yazma kuralları
--
--    Doğrudan yazma (RLS + sütun GRANT'leri) AÇIK kalır; eksik iş
--    kuralları trigger'la eklenir. BEFORE trigger satır kilidi altında
--    güncel OLD ile çalıştığından create_order / cancel_order ile yarışmaz
--    (onlar yalnızca kalan_adet'i günceller ve bu trigger'ı tetiklemez).
--
--    Kurallar yalnızca istemci yazımlarına uygulanır (current_user =
--    authenticated). postgres (seed, kontrol betikleri, security definer
--    RPC'ler) ve ileride service role muaftır. Fonksiyon bu yüzden
--    security definer DEĞİL (definer'da current_user hep sahip olurdu).
--
--    INSERT:
--      - üye değilse ya da işletme onaylı değilse kural uygulanmaz; RLS
--        (bags_insert_member) zaten 42501 ile reddeder;
--      - teslim günü bugün (Europe/Istanbul) olmalı (GB009): form ve
--        create_order yalnızca bugünün paketini destekler;
--      - teslim_bitis > şimdi (GB010).
--    UPDATE:
--      - işletme onaylı olmalı (GB008; RLS yalnızca insert'te bakıyordu);
--      - teslim günü değişemez (GB009);
--      - teslim_bitis > şimdi (GB010): süresi bitmiş paket düzenlenemez,
--        bitiş geçmişe çekilemez;
--      - satılan (adet − kalan_adet) > 0 ise normal_fiyat, satis_fiyati,
--        teslim_baslangic, teslim_bitis değişemez (GB011): müşteri o fiyat
--        ve saate göre sipariş verdi, my_orders bunları paketten okur.
--        baslik, aciklama, etiketler, adet serbest (adet ≥ satılan:
--        set_bag_kalan_adet).
--    DELETE: ek kural yok (siparişi olan paket FK restrict ile silinemez).
--
--    Mock'taki "günde 1 paket" sınırı bilerek ZORLANMAZ: şema ve
--    create_order çok paketi destekler; sınır işletme panelinindir.
-- ---------------------------------------------------------------------
create function public.enforce_bag_business_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_durum public.isletme_durumu;
  v_gun   date := (new.teslim_baslangic at time zone 'Europe/Istanbul')::date;
begin
  if current_user <> 'authenticated' then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if not private.is_business_member(new.business_id) then
      return new;  -- RLS reddedecek
    end if;

    select b.durum into v_durum
    from public.businesses b
    where b.id = new.business_id;

    if v_durum is distinct from 'onaylandi' then
      return new;  -- RLS reddedecek
    end if;

    if v_gun <> (now() at time zone 'Europe/Istanbul')::date then
      raise exception using
        errcode = 'GB009',
        message = 'Paket yalnızca bugün için açılabilir.';
    end if;

    if new.teslim_bitis <= now() then
      raise exception using
        errcode = 'GB010',
        message = 'Teslim bitişi şu andan sonra olmalı.';
    end if;

    return new;
  end if;

  -- UPDATE
  select b.durum into v_durum
  from public.businesses b
  where b.id = new.business_id;

  if v_durum is distinct from 'onaylandi' then
    raise exception using
      errcode = 'GB008',
      message = 'İşletme onaylı değil; paket değiştirilemez.';
  end if;

  if v_gun <> old.tarih then
    raise exception using
      errcode = 'GB009',
      message = 'Paketin teslim günü değiştirilemez.';
  end if;

  if new.teslim_bitis <= now() then
    raise exception using
      errcode = 'GB010',
      message = 'Teslim bitişi şu andan sonra olmalı; süresi biten paket değiştirilemez.';
  end if;

  if old.adet - old.kalan_adet > 0
     and (new.normal_fiyat     is distinct from old.normal_fiyat
       or new.satis_fiyati     is distinct from old.satis_fiyati
       or new.teslim_baslangic is distinct from old.teslim_baslangic
       or new.teslim_bitis     is distinct from old.teslim_bitis) then
    raise exception using
      errcode = 'GB011',
      message = 'Satış başladıktan sonra fiyat ve teslim saatleri değiştirilemez.';
  end if;

  return new;
end;
$$;

revoke execute on function public.enforce_bag_business_rules() from public, anon, authenticated;

-- Ad sırası: bags_business_rules < bags_set_kalan_adet < bags_set_tarih;
-- kurallar önce çalışır (OLD.tarih ve OLD.kalan_adet'e bakar).
create trigger bags_business_rules
  before insert or update of baslik, aciklama, normal_fiyat, satis_fiyati,
                             adet, teslim_baslangic, teslim_bitis, etiketler
  on public.bags
  for each row execute function public.enforce_bag_business_rules();

-- ---------------------------------------------------------------------
-- add_bag_quantity: satıştaki pakete adet ekler. İstemci toplamı kendisi
-- hesaplayıp `adet`e yazmasın diye (iki çalışan aynı anda eklerse biri
-- kaybolurdu) atomik: adet = adet + n; set_bag_kalan_adet satılanı
-- koruyarak kalan_adet'i de n artırır. Dönüş: yeni kalan_adet.
--   paket yok GB012 · üye değil GB002 · işletme onaylı değil GB008 ·
--   teslim bitti GB010 · n 1..1000 dışı 22023
-- ---------------------------------------------------------------------
create function public.add_bag_quantity(p_bag_id uuid, p_adet integer)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_bag   record;
  v_kalan integer;
begin
  if auth.uid() is null then
    raise exception using errcode = 'GB001', message = 'Oturum açılmamış.';
  end if;

  if p_adet is null or p_adet not between 1 and 1000 then
    raise exception using
      errcode = '22023',
      message = format('Eklenecek adet 1 ile 1000 arasında olmalı (gelen: %s).', p_adet);
  end if;

  select bg.business_id, bg.teslim_bitis, b.durum
    into v_bag
  from public.bags bg
  join public.businesses b on b.id = bg.business_id
  where bg.id = p_bag_id;

  if not found then
    raise exception using errcode = 'GB012', message = 'Paket bulunamadı.';
  end if;

  perform private.require_member(v_bag.business_id);

  if v_bag.durum <> 'onaylandi' then
    raise exception using
      errcode = 'GB008',
      message = 'İşletme onaylı değil; paket değiştirilemez.';
  end if;

  if now() >= v_bag.teslim_bitis then
    raise exception using
      errcode = 'GB010',
      message = 'Teslim saati biten pakete adet eklenemez.';
  end if;

  update public.bags
     set adet = adet + p_adet
   where id = p_bag_id
  returning kalan_adet into v_kalan;

  return v_kalan;
end;
$$;

comment on function public.add_bag_quantity(uuid, integer) is
  'Pakete atomik adet ekler (üyeler); dönüş yeni kalan_adet. '
  'Hatalar GB001, GB002, GB008, GB010, GB012, 22023.';

revoke execute on function public.add_bag_quantity(uuid, integer) from public, anon, authenticated;
grant  execute on function public.add_bag_quantity(uuid, integer) to authenticated;

-- ---------------------------------------------------------------------
-- 9. pickup_attempts: teslim doğrulama denemeleri (kaba kuvvet sınırı ve
--    iz kaydı). Denenen kod SAKLANMAZ (neredeyse doğru kodlar sızmasın).
--    order_id: deneme bu işletmenin bir siparişine bağlanabildiyse dolu;
--    elle girilip bulunamayan kod ya da bulunamayan sipariş id'sinde null.
--    İstemciye hiçbir yetki yok; yalnızca verify_pickup yazar/okur.
-- ---------------------------------------------------------------------
create table public.pickup_attempts (
  id               uuid primary key default gen_random_uuid(),
  business_id      uuid not null references public.businesses (id) on delete cascade,
  order_id         uuid references public.orders (id) on delete cascade,
  user_id          uuid references public.users (id) on delete set null,
  basarili         boolean not null,
  olusturma_zamani timestamptz not null default now()
);

create index pickup_attempts_order_idx
  on public.pickup_attempts (order_id, olusturma_zamani)
  where not basarili and order_id is not null;
create index pickup_attempts_business_idx
  on public.pickup_attempts (business_id, olusturma_zamani)
  where not basarili and order_id is null;

alter table public.pickup_attempts enable row level security;
revoke all on public.pickup_attempts from anon, authenticated;

comment on table public.pickup_attempts is
  'verify_pickup denemeleri. Politika ve istemci yetkisi yok; kod saklanmaz.';

-- ---------------------------------------------------------------------
-- 10. verify_pickup: teslim doğrulama (sahip + çalışan).
--
--   p_order_id dolu : QR okutuldu (gidaapp:order:<id>:<kod>); sipariş id
--                     ile bulunur, kod eşleşmeli.
--   p_order_id null : kod elle girildi; BU işletmenin siparişlerinde
--                     aranır (bugünkü aktif > bugünkü > diğer).
--   p_erken_izin    : teslim saati başlamadan teslim (işletme uyarıyı
--                     onayladıktan sonra true ile tekrar çağrılır).
--
--   Oturum / üyelik / parametre hataları raise edilir (GB001, GB002).
--   İŞ SONUÇLARI raise EDİLMEZ, `sonuc` alanında döner; çünkü raise tüm
--   transaction'ı, dolayısıyla yanlış deneme kaydını da geri alır.
--
--   sonuc            anlam                          istemci (7b)
--   teslim_edildi    başarılı                       Order
--   kod_bulunamadi   kod biçimi bozuk / yanlış /    PickupCodeNotFoundException
--                    sipariş yok
--   baska_isletme    sipariş başka işletmenin       PickupWrongBusinessException
--   bugun_degil      teslim günü bugün değil        PickupNotTodayException
--   iptal            sipariş iptal edilmiş          PickupCancelledException
--   zaten_teslim     zaten teslim edilmiş           AlreadyPickedUpException
--   suresi_gecti     teslim bitişi geçti (gelmedi)  PickupExpiredException
--   erken            teslim saati başlamadı         PickupTooEarlyException
--   kilitli          çok fazla yanlış deneme        (yeni tür, 7b)
--
--   Kontrol sırası (mock ile aynı): kod biçimi → sipariş → işletme →
--   bugün mü → iptal / zaten teslim / süresi geçti → erken → teslim.
--
--   Kaba kuvvet (pencere 15 dk, kilit SÜRELİ: kalıcı kilit kusuru olmayan
--   müşteriyi "gelmedi"ye düşürürdü):
--     * sipariş başına 5 yanlış kod → sipariş, son yanlıştan 15 dk
--       sonrasına kadar kilitli (doğru kod da reddedilir; kilitliyken
--       denemeler sayılmaz, kilit uzamaz);
--     * siparişe bağlanamayan 10 yanlış (elle kod, bulunamayan / başka
--       işletmeye ait id + yanlış kod) → bu tür denemeler işletme için
--       15 dk kilitli. Kendi siparişini QR ile okutmak bundan etkilenmez.
--     * `baska_isletme` yalnızca id + DOĞRU kod ile döner (müşteri yanlış
--       dükkâna gelmiş); yanlış kodla `kod_bulunamadi` (sipariş id'sinin
--       varlığı sızmaz). Elle kodla başka işletmenin siparişi aranmaz.
--     * Biçimi bozuk kod (6 rakam değil) tahmin sayılmaz, kaydedilmez.
--   İşletme başına advisory kilit sayımı ve teslimi sıraya sokar.
--
--   Başarıda tek koşullu UPDATE: durum = teslim_edildi, teslim_zamani =
--   şimdi, odeme_durumu = alindi (teslimde ödemede para o an alınır;
--   online'da zaten alindi) WHERE durum = 'odendi'.
--
--   Sipariş alanları yalnızca kod eşleşmiş ve sipariş bu işletmeninse
--   doludur. Teslim kodu hiçbir koşulda dönmez.
-- ---------------------------------------------------------------------
create type public.pickup_result as (
  sonuc            text,
  -- kod_bulunamadi'da kalan yanlış deneme hakkı; kilitli'de 0.
  kalan_deneme     integer,
  -- Kilit açılma zamanı (kilitli'de ve son hakkı tüketen denemede).
  kilit_bitis      timestamptz,
  order_id         uuid,
  bag_id           uuid,
  baslik           text,
  musteri_ad       text,
  adet             integer,
  tutar            numeric(10, 2),
  teslim_baslangic timestamptz,
  teslim_bitis     timestamptz,
  durum            public.siparis_durumu,
  odeme_yontemi    public.odeme_yontemi,
  odeme_durumu     public.odeme_durumu,
  teslim_zamani    timestamptz
);

create function public.verify_pickup(
  p_business_id uuid,
  p_kod         text,
  p_order_id    uuid default null,
  p_erken_izin  boolean default false
)
returns public.pickup_result
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c_siparis_sinir constant integer  := 5;
  c_isletme_sinir constant integer  := 10;
  c_pencere       constant interval := interval '15 minutes';

  v_uid      uuid := auth.uid();
  v_kod      text := btrim(coalesce(p_kod, ''));
  v_bugun    date := (now() at time zone 'Europe/Istanbul')::date;
  v_order_id uuid := p_order_id;
  v_o        record;
  v_bulundu   boolean := false;
  v_bizim     boolean := false;
  v_kod_dogru boolean := false;
  v_yanlis   integer;
  v_son      timestamptz;
  v_res      public.pickup_result;
begin
  perform private.require_member(p_business_id);  -- GB001 / GB002

  if v_kod !~ '^[0-9]{6}$' then
    v_res.sonuc := 'kod_bulunamadi';
    return v_res;
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(format('verify_pickup:%s', p_business_id), 0)
  );

  -- Elle kod: önce işletme kilidi, sonra bu işletmenin siparişlerinde ara.
  if p_order_id is null then
    select count(*)::integer, max(a.olusturma_zamani)
      into v_yanlis, v_son
    from public.pickup_attempts a
    where a.business_id = p_business_id
      and a.order_id is null
      and not a.basarili
      and a.olusturma_zamani > now() - c_pencere;

    if v_yanlis >= c_isletme_sinir then
      v_res.sonuc        := 'kilitli';
      v_res.kalan_deneme := 0;
      v_res.kilit_bitis  := v_son + c_pencere;
      return v_res;
    end if;

    select o.id into v_order_id
    from public.order_pickup_codes c
    join public.orders o on o.id = c.order_id
    join public.bags bg  on bg.id = o.bag_id
    where c.teslim_kodu = v_kod
      and bg.business_id = p_business_id
    order by (bg.tarih = v_bugun and o.durum = 'odendi' and now() < bg.teslim_bitis) desc,
             (bg.tarih = v_bugun) desc,
             o.olusturma_zamani desc,
             o.id
    limit 1;
  end if;

  if v_order_id is not null then
    select o.id, o.bag_id, o.user_id, o.durum, o.odeme_yontemi, o.odeme_durumu,
           o.adet, o.tutar, o.teslim_zamani,
           bg.business_id, bg.baslik, bg.tarih, bg.teslim_baslangic, bg.teslim_bitis,
           c.teslim_kodu
      into v_o
    from public.orders o
    join public.bags bg on bg.id = o.bag_id
    left join public.order_pickup_codes c on c.order_id = o.id
    where o.id = v_order_id
    for update of o;

    -- v_o yalnızca satır bulunduysa okunur (atanmamış kayda dokunulmaz).
    if found then
      v_bulundu   := true;
      v_bizim     := v_o.business_id = p_business_id;
      v_kod_dogru := v_o.teslim_kodu is not distinct from v_kod;
    end if;
  end if;

  if v_bizim then
    -- Bu işletmenin siparişi: sipariş başına sınır.
    select count(*)::integer, max(a.olusturma_zamani)
      into v_yanlis, v_son
    from public.pickup_attempts a
    where a.order_id = v_o.id
      and not a.basarili
      and a.olusturma_zamani > now() - c_pencere;

    if v_yanlis >= c_siparis_sinir then
      v_res.sonuc        := 'kilitli';
      v_res.kalan_deneme := 0;
      v_res.kilit_bitis  := v_son + c_pencere;
      return v_res;
    end if;

    if not v_kod_dogru then
      insert into public.pickup_attempts (business_id, order_id, user_id, basarili)
      values (p_business_id, v_o.id, v_uid, false);

      v_res.sonuc        := 'kod_bulunamadi';
      v_res.kalan_deneme := c_siparis_sinir - v_yanlis - 1;
      if v_res.kalan_deneme = 0 then
        v_res.kilit_bitis := now() + c_pencere;
      end if;
      return v_res;
    end if;
  else
    -- Siparişe bağlanamayan deneme: işletme sayacı. (Elle kodda kilit
    -- yukarıda kontrol edildi ve v_yanlis o sayımı taşıyor.)
    if p_order_id is not null then
      select count(*)::integer, max(a.olusturma_zamani)
        into v_yanlis, v_son
      from public.pickup_attempts a
      where a.business_id = p_business_id
        and a.order_id is null
        and not a.basarili
        and a.olusturma_zamani > now() - c_pencere;

      if v_yanlis >= c_isletme_sinir then
        v_res.sonuc        := 'kilitli';
        v_res.kalan_deneme := 0;
        v_res.kilit_bitis  := v_son + c_pencere;
        return v_res;
      end if;

      -- Doğru kodu elinde tutan (müşteri yanlış dükkânda): tahmin değil.
      if v_bulundu and v_kod_dogru then
        v_res.sonuc := 'baska_isletme';
        return v_res;
      end if;
    end if;

    insert into public.pickup_attempts (business_id, order_id, user_id, basarili)
    values (p_business_id, null, v_uid, false);

    v_res.sonuc        := 'kod_bulunamadi';
    v_res.kalan_deneme := c_isletme_sinir - v_yanlis - 1;
    if v_res.kalan_deneme = 0 then
      v_res.kilit_bitis := now() + c_pencere;
    end if;
    return v_res;
  end if;

  -- Buradan sonra: sipariş bu işletmenin ve kod doğru.
  v_res.order_id         := v_o.id;
  v_res.bag_id           := v_o.bag_id;
  v_res.baslik           := v_o.baslik;
  v_res.musteri_ad       := private.kisa_ad(
                              (select u.ad from public.users u where u.id = v_o.user_id)
                            );
  v_res.adet             := v_o.adet;
  v_res.tutar            := v_o.tutar;
  v_res.teslim_baslangic := v_o.teslim_baslangic;
  v_res.teslim_bitis     := v_o.teslim_bitis;
  v_res.durum            := v_o.durum;
  v_res.odeme_yontemi    := v_o.odeme_yontemi;
  v_res.odeme_durumu     := v_o.odeme_durumu;
  v_res.teslim_zamani    := v_o.teslim_zamani;

  if v_o.tarih <> v_bugun then
    v_res.sonuc := 'bugun_degil';
  elsif v_o.durum in ('iptal_musteri', 'iptal_isletme') then
    v_res.sonuc := 'iptal';
  elsif v_o.durum = 'teslim_edildi' then
    v_res.sonuc := 'zaten_teslim';
  elsif v_o.durum = 'gelmedi' or now() >= v_o.teslim_bitis then
    v_res.sonuc := 'suresi_gecti';
  elsif now() < v_o.teslim_baslangic and not coalesce(p_erken_izin, false) then
    v_res.sonuc := 'erken';
  else
    update public.orders
       set durum         = 'teslim_edildi',
           teslim_zamani = now(),
           odeme_durumu  = 'alindi'
     where id = v_o.id
       and durum = 'odendi';

    if not found then
      -- Satır FOR UPDATE ile kilitli ve durum odendi idi; buraya düşülmez.
      raise exception using errcode = 'XX000', message = 'Teslim kaydedilemedi.';
    end if;

    insert into public.pickup_attempts (business_id, order_id, user_id, basarili)
    values (p_business_id, v_o.id, v_uid, true);

    v_res.sonuc         := 'teslim_edildi';
    v_res.durum         := 'teslim_edildi';
    v_res.odeme_durumu  := 'alindi';
    v_res.teslim_zamani := now();
  end if;

  return v_res;
end;
$$;

comment on function public.verify_pickup(uuid, text, uuid, boolean) is
  'Teslim doğrulama (üyeler): QR (id + kod) ya da elle kod. Sonuç `sonuc` alanında '
  '(teslim_edildi | kod_bulunamadi | baska_isletme | bugun_degil | iptal | zaten_teslim | '
  'suresi_gecti | erken | kilitli); yanlış denemeler pickup_attempts''e yazılır '
  '(sipariş başına 5, 15 dk kilit). Teslim kodu dönmez. Hatalar GB001, GB002.';

revoke execute on function public.verify_pickup(uuid, text, uuid, boolean)
  from public, anon, authenticated;
grant  execute on function public.verify_pickup(uuid, text, uuid, boolean)
  to authenticated;
