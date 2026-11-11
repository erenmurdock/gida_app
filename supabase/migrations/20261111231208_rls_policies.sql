-- =====================================================================
-- rls_policies: RLS politikaları ve tablo/sütun yetkileri (Aşama 3a)
--
-- Roller:
--   anon          : giriş öncesi göz atma. YALNIZCA onaylı işletmeleri
--                   (herkese açık sütunlar) ve onların paketlerini okur.
--   authenticated : müşteri; işletme üyeliği (sahip/calisan) satır
--                   bazında private.is_business_member / _owner ile
--                   anlaşılır.
--
-- İlkeler:
--   * Supabase'in public tablolara verdiği varsayılan yetkilere
--     güvenilmez: her tabloda önce `revoke all`, sonra yalnızca gereken
--     yetkiler (gerekirse sütun bazlı) açıkça verilir. Yeni tablo
--     ekleyen her migration aynı düzeni izlemeli.
--   * Sütunla korunan alanlar politikada değil GRANT'te korunur:
--       - businesses.commission_rate, free_until, onay_zamani
--       - orders.commission_rate, odeme_id
--     hiçbir istemci rolüne SELECT olarak verilmez (işletme paneli
--     bunları sonraki adımda RPC ile alacak). Bu yüzden istemci bu iki
--     tabloda `select *` KULLANAMAZ (permission denied); sütunlar açıkça
--     yazılmalı.
--   * Yazılamayan alanlar (users.is_admin/email/telefon, işletmenin
--     durum/komisyon alanları, bags.kalan_adet/business_id ...) için
--     UPDATE/INSERT yetkisi verilmez.
--   * private.* fonksiyonlarını kullanan HER politika `to authenticated`
--     ile sınırlıdır; anon'un değerlendirdiği hiçbir politika private
--     şemasına dokunmaz (anon'un o şemada yetkisi yok).
--   * Politikalar business_members'ı doğrudan sorgulamaz (RLS
--     özyinelemesi olmasın); security definer yardımcıları kullanır.
--
-- Bilerek AÇILMAYANLAR (sonraki adımlar):
--   * İşletmenin müşteri adını görmesi: users politikası açılmaz; en az
--     veriyle dönen bir RPC ile çözülecek.
--   * orders / order_pickup_codes / business_members / businesses /
--     business_private yazma işlemleri: RPC'ler (create_order,
--     cancel_order, verify_pickup, işletme başvurusu ...).
--   * reviews.yorum (2. aşama).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. private şeması ve yardımcı fonksiyonlar
--    Data API bu şemayı yayınlamaz: fonksiyonlar /rpc ile çağrılamaz.
-- ---------------------------------------------------------------------
create schema if not exists private;

revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create function private.is_business_member(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
  );
$$;

create function private.is_business_owner(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
      and m.rol = 'sahip'
  );
$$;

revoke execute on function private.is_business_member(uuid) from public, anon, authenticated;
revoke execute on function private.is_business_owner(uuid)  from public, anon, authenticated;
grant  execute on function private.is_business_member(uuid) to authenticated;
grant  execute on function private.is_business_owner(uuid)  to authenticated;

-- ---------------------------------------------------------------------
-- 2. Varsayılan yetkileri geri al
-- ---------------------------------------------------------------------
revoke all on public.users              from anon, authenticated;
revoke all on public.businesses         from anon, authenticated;
revoke all on public.business_private   from anon, authenticated;
revoke all on public.business_members   from anon, authenticated;
revoke all on public.favorites          from anon, authenticated;
revoke all on public.bags               from anon, authenticated;
revoke all on public.orders             from anon, authenticated;
revoke all on public.order_pickup_codes from anon, authenticated;
revoke all on public.reviews            from anon, authenticated;

-- ---------------------------------------------------------------------
-- 3. users: kişi yalnızca kendi satırını okur, yalnızca `ad`ı günceller.
--    is_admin, telefon, email istemciden değişmez (telefon/e-posta
--    değişimi Aşama 4'te auth üzerinden). Insert/delete yok.
-- ---------------------------------------------------------------------
grant select     on public.users to authenticated;
grant update (ad) on public.users to authenticated;

create policy users_select_own on public.users
  for select to authenticated
  using (id = (select auth.uid()));

create policy users_update_own on public.users
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- 4. businesses: herkes onaylıları, üyeler kendi işletmesini her
--    durumda okur. Yalnızca sahip ad/adres/konum/kategori günceller.
--    Insert/delete yok (başvuru Aşama 7'de RPC ile).
-- ---------------------------------------------------------------------
grant select (id, ad, adres, konum, kategori, durum, olusturma_zamani)
  on public.businesses to anon, authenticated;
grant update (ad, adres, konum, kategori)
  on public.businesses to authenticated;

create policy businesses_select_approved on public.businesses
  for select to anon, authenticated
  using (durum = 'onaylandi');

create policy businesses_select_member on public.businesses
  for select to authenticated
  using (private.is_business_member(id));

create policy businesses_update_owner on public.businesses
  for update to authenticated
  using (private.is_business_owner(id))
  with check (private.is_business_owner(id));

-- ---------------------------------------------------------------------
-- 5. business_private: yalnızca sahip okur ve günceller (çalışan
--    IBAN'ı görmez). Insert/delete yok.
-- ---------------------------------------------------------------------
grant select on public.business_private to authenticated;
grant update (yetkili_ad, vergi_no, iban) on public.business_private to authenticated;

create policy business_private_select_owner on public.business_private
  for select to authenticated
  using (private.is_business_owner(business_id));

create policy business_private_update_owner on public.business_private
  for update to authenticated
  using (private.is_business_owner(business_id))
  with check (private.is_business_owner(business_id));

-- ---------------------------------------------------------------------
-- 6. business_members: kişi kendi üyeliklerini, sahip kendi
--    işletmesinin üyelerini okur. Yazma yok (RPC ile).
-- ---------------------------------------------------------------------
grant select on public.business_members to authenticated;

create policy business_members_select_own on public.business_members
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy business_members_select_owner on public.business_members
  for select to authenticated
  using (private.is_business_owner(business_id));

-- ---------------------------------------------------------------------
-- 7. favorites: kişi yalnızca kendi satırlarını okur/ekler/siler,
--    `bildirim`i günceller. Yalnızca onaylı işletme favorilenebilir.
-- ---------------------------------------------------------------------
grant select, delete on public.favorites to authenticated;
grant insert (user_id, business_id, bildirim) on public.favorites to authenticated;
grant update (bildirim) on public.favorites to authenticated;

create policy favorites_select_own on public.favorites
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy favorites_insert_own on public.favorites
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1
      from public.businesses b
      where b.id = business_id
        and b.durum = 'onaylandi'
    )
  );

create policy favorites_update_own on public.favorites
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy favorites_delete_own on public.favorites
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- 8. bags: herkes onaylı işletmelerin paketlerini, üyeler kendi
--    işletmesinin paketlerini her durumda okur. Üyeler (sahip +
--    calisan) kendi işletmesine paket ekler/günceller/siler.
--    kalan_adet, tarih, id, olusturma_zamani istemciden yazılamaz;
--    business_id güncellenemez (UPDATE yetkisi yok).
-- ---------------------------------------------------------------------
grant select on public.bags to anon, authenticated;
grant insert (business_id, baslik, aciklama, normal_fiyat, satis_fiyati,
              adet, teslim_baslangic, teslim_bitis, etiketler)
  on public.bags to authenticated;
grant update (baslik, aciklama, normal_fiyat, satis_fiyati,
              adet, teslim_baslangic, teslim_bitis, etiketler)
  on public.bags to authenticated;
grant delete on public.bags to authenticated;

-- anon da değerlendirir: private'a dokunmaz, yalnızca businesses'ın
-- anon'a açık politikası (durum = onaylandi) üzerinden çalışır.
create policy bags_select_approved on public.bags
  for select to anon, authenticated
  using (
    exists (
      select 1
      from public.businesses b
      where b.id = business_id
        and b.durum = 'onaylandi'
    )
  );

create policy bags_select_member on public.bags
  for select to authenticated
  using (private.is_business_member(business_id));

-- Beklemedeki / reddedilmiş işletme paket açamaz.
create policy bags_insert_member on public.bags
  for insert to authenticated
  with check (
    private.is_business_member(business_id)
    and exists (
      select 1
      from public.businesses b
      where b.id = business_id
        and b.durum = 'onaylandi'
    )
  );

create policy bags_update_member on public.bags
  for update to authenticated
  using (private.is_business_member(business_id))
  with check (private.is_business_member(business_id));

-- Siparişi olan paket orders FK'si (on delete restrict) ile zaten silinemez.
create policy bags_delete_member on public.bags
  for delete to authenticated
  using (private.is_business_member(business_id));

-- ---------------------------------------------------------------------
-- Trigger: kalan_adet yalnızca türetilir.
--   insert       : kalan_adet := adet (yeni paketin satışı 0).
--   update adet  : satılan (= eski adet − eski kalan_adet) korunur;
--                  adet satılanın altına inemez.
-- create_order / cancel_order yalnızca kalan_adet'i güncelleyeceğinden
-- bu trigger'ı tetiklemez. Eşzamanlı güncellemede READ COMMITTED satırı
-- yeniden okur ve trigger güncel OLD ile çalışır.
-- ---------------------------------------------------------------------
create function public.set_bag_kalan_adet()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_satilan integer;
begin
  if tg_op = 'INSERT' then
    new.kalan_adet := new.adet;
  elsif new.adet is distinct from old.adet then
    v_satilan := old.adet - old.kalan_adet;
    if new.adet < v_satilan then
      raise exception using
        errcode = 'check_violation',
        message = format(
          'Paket adedi (%s) satılan sayısından (%s) az olamaz.',
          new.adet, v_satilan
        );
    end if;
    new.kalan_adet := new.adet - v_satilan;
  end if;
  return new;
end;
$$;

revoke execute on function public.set_bag_kalan_adet() from public, anon, authenticated;

create trigger bags_set_kalan_adet
  before insert or update of adet on public.bags
  for each row execute function public.set_bag_kalan_adet();

-- ---------------------------------------------------------------------
-- 9. orders: müşteri kendi siparişlerini, üyeler kendi işletmesinin
--    paketlerine ait siparişleri okur. commission_rate ve odeme_id
--    okunamaz. Insert/update/delete yok (RPC ile).
-- ---------------------------------------------------------------------
grant select (id, bag_id, user_id, durum, odeme_yontemi, odeme_durumu,
              tutar, olusturma_zamani, teslim_zamani)
  on public.orders to authenticated;

create policy orders_select_own on public.orders
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy orders_select_member on public.orders
  for select to authenticated
  using (
    exists (
      select 1
      from public.bags b
      where b.id = bag_id
        and private.is_business_member(b.business_id)
    )
  );

-- ---------------------------------------------------------------------
-- 10. order_pickup_codes: YALNIZCA sipariş sahibi okur. İşletme
--     üyeleri için politika yok: hiçbir koşulda okuyamazlar (teslim
--     verify_pickup içinde doğrulanacak). Yazma yok.
-- ---------------------------------------------------------------------
grant select on public.order_pickup_codes to authenticated;

create policy order_pickup_codes_select_owner on public.order_pickup_codes
  for select to authenticated
  using (
    exists (
      select 1
      from public.orders o
      where o.id = order_id
        and o.user_id = (select auth.uid())
    )
  );

-- ---------------------------------------------------------------------
-- 11. reviews: sipariş sahibi kendi puanını okur; yalnızca kendi
--     teslim edilmiş siparişine puan ekler (unique tek puanı garanti
--     eder). Üyeler kendi işletmesinin puanlarını okur. Güncelleme /
--     silme yok. `yorum` 2. aşamada ayrı GRANT ile açılacak.
-- ---------------------------------------------------------------------
grant select on public.reviews to authenticated;
grant insert (order_id, puan) on public.reviews to authenticated;

create policy reviews_select_own on public.reviews
  for select to authenticated
  using (
    exists (
      select 1
      from public.orders o
      where o.id = order_id
        and o.user_id = (select auth.uid())
    )
  );

create policy reviews_select_member on public.reviews
  for select to authenticated
  using (
    exists (
      select 1
      from public.orders o
      join public.bags b on b.id = o.bag_id
      where o.id = order_id
        and private.is_business_member(b.business_id)
    )
  );

create policy reviews_insert_own on public.reviews
  for insert to authenticated
  with check (
    exists (
      select 1
      from public.orders o
      where o.id = order_id
        and o.user_id = (select auth.uid())
        and o.durum = 'teslim_edildi'
    )
  );
