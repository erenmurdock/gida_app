-- =====================================================================
-- make_owner_dev.sql: YALNIZCA DEV projesi.
--
-- Telefonla giriş yapmış (public.users satırı oluşmuş) kullanıcıyı Moda
-- Fırını'nın (seed_dev.sql'deki biz-1) `sahip` üyesi yapar. Önce
-- seed_dev.sql çalışmış olmalı. Tekrar çalıştırılabilir.
--
-- Kullanım: aşağıdaki telefonu düzenle, SQL Editor'de çalıştır.
-- =====================================================================

begin;

do $$
declare
  -- >>> DÜZENLE: ülke kodlu, yalnızca rakam (auth.users.phone biçimi).
  v_telefon     text := '905550000001';
  -- Moda Fırını (seed_dev.sql sabit uuid'si).
  v_business_id uuid := '00000000-0000-4000-8000-000000000001';
  v_user_id     uuid;
  v_adet        int;
begin
  if not exists (select 1 from public.businesses where id = v_business_id) then
    raise exception 'Moda Fırını yok; önce supabase/dev/seed_dev.sql çalıştırılmalı.';
  end if;

  select count(*), min(id::text)::uuid
    into v_adet, v_user_id
  from public.users
  where regexp_replace(coalesce(telefon, ''), '\D', '', 'g')
        = regexp_replace(v_telefon, '\D', '', 'g');

  if v_adet = 0 then
    raise exception
      'Telefonu % olan public.users kullanıcısı yok. Önce uygulamadan bu telefonla giriş yap.',
      v_telefon;
  elsif v_adet > 1 then
    raise exception '% telefonlu birden fazla kullanıcı var (%).', v_telefon, v_adet;
  end if;

  insert into public.business_members (user_id, business_id, rol)
  values (v_user_id, v_business_id, 'sahip')
  on conflict (user_id, business_id) do update set rol = 'sahip';

  raise notice 'Tamam: % (%) artık Moda Fırını sahibi.', v_user_id, v_telefon;
end
$$;

-- Doğrulama: işletmenin üyeleri.
select m.user_id, u.telefon, m.rol
from public.business_members m
join public.users u on u.id = m.user_id
where m.business_id = '00000000-0000-4000-8000-000000000001';

commit;
