-- =====================================================================
-- isletme_onay.sql: işletme başvurularını Supabase SQL Editor'den
-- onaylama / reddetme (admin paneli gelene kadar). Dev ve prod'da aynı.
--
-- Neden doğrudan `private.*_core`: SQL Editor `postgres` rolüyle çalışır
-- ve auth.uid() boştur; public.approve_business (users.is_admin ister)
-- burada GB001 verir. Çekirdek fonksiyonlara istemci rolleri erişemez
-- (EXECUTE yok, `private` şeması API'de yayınlanmaz); SQL Editor'e
-- erişebilen kişi zaten veritabanı yöneticisidir. Tabloyu elle
-- güncellemek yerine çekirdeği çağır: onay_zamani, free_until (onay + 1
-- ay) ve durum geçişleri orada korunur.
--
-- Kullanım: 1. adımı çalıştır, id'yi kopyala, 2. ya da 3. adımdaki
-- satırın yorumunu kaldırıp id'yi yapıştır ve çalıştır.
-- =====================================================================

-- 1. Bekleyen başvurular (en eski önce).
select b.id,
       b.ad,
       b.kategori,
       b.adres,
       b.olusturma_zamani,
       bp.yetkili_ad,
       bp.vergi_no,
       bp.iban,
       u.ad      as basvuran_ad,
       u.telefon as basvuran_telefon
from public.businesses b
left join public.business_private bp on bp.business_id = b.id
left join public.business_members m  on m.business_id = b.id and m.rol = 'sahip'
left join public.users u             on u.id = m.user_id
where b.durum = 'beklemede'
order by b.olusturma_zamani;

-- 2. Onayla. İkinci parametre ücretsiz dönemden SONRAKİ komisyon oranı
--    (0.15 = %15); verilmezse işletmedeki değer (varsayılan 0.15) kalır.
-- select private.approve_business_core('<isletme-id>');
-- select private.approve_business_core('<isletme-id>', 0.12);

-- 3. Reddet (yalnızca beklemedeki başvuru).
-- select private.reject_business_core('<isletme-id>');

-- 4. Sonucu gör.
-- select id, ad, durum, onay_zamani, free_until, commission_rate
-- from public.businesses where id = '<isletme-id>';

-- Bir kullanıcıyı admin yapmak (uygulamadan approve_business /
-- reject_business çağırabilsin diye; ileride admin paneli):
-- update public.users set is_admin = true where telefon = '905XXXXXXXXX';
