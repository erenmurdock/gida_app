-- =====================================================================
-- Bildirim postacısı tetikleyicisi (B2b).
--
-- Her dakika pg_cron, kuyrukta alınabilir iş varsa pg_net ile Edge
-- Function'ı (send-notifications) çağırır; fonksiyon claim_notifications →
-- FCM → complete_notification akışını yürütür.
--
--   private.trigger_notification_sender()
--       Vault'tan proje adresini ve paylaşılan sırrı okur; biri yok ya da
--       boşsa sessizce döner (hata yok). Gerisini iç fonksiyona bırakır.
--   private.request_notification_sender(p_url, p_secret)
--       p_url / p_secret boşsa istek atmaz; kuyrukta alınabilir iş
--       yoksa istek atmaz; varsa net.http_post ile Edge Function'ı çağırır.
--       Kontrol betiği bunu sahte değerlerle sınar (gerçek sırlara dokunmadan).
--   cron işi 'bildirim-gonder' (* * * * *).
--
-- Bu dosyada adres ya da sır YOK. Vault'a (SQL Editor, bir kez) iki kayıt
-- yazılır: bildirim_proje_url (proje adresi) ve bildirim_cron_secret
-- (Edge Function secret'ı BILDIRIM_CRON_SECRET ile AYNI değer). Adımlar
-- CLAUDE.md "Bildirimler (B2b: postacı)" bölümünde.
-- =====================================================================

create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------------
-- İç fonksiyon: kuyruk kontrolü + istek
-- ---------------------------------------------------------------------
create function private.request_notification_sender(p_url text, p_secret text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if coalesce(btrim(p_url), '') = '' or coalesce(btrim(p_secret), '') = '' then
    return;
  end if;

  -- claim_notifications'ın alma koşuluyla aynı (süresi dolanlar da alınır:
  -- suresi_doldu yapılmaları için).
  if not exists (
    select 1
    from public.notification_outbox q
    where (q.durum in ('bekliyor', 'hata') and q.sonraki_deneme <= now())
       or (q.durum = 'gonderiliyor' and q.kilit_bitis < now())
  ) then
    return;
  end if;

  perform net.http_post(
    url := rtrim(btrim(p_url), '/') || '/functions/v1/send-notifications',
    body := '{}'::jsonb,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-bildirim-secret', btrim(p_secret)
    ),
    timeout_milliseconds := 120000
  );
end;
$$;

-- ---------------------------------------------------------------------
-- Dış fonksiyon: Vault'tan okur, iç fonksiyonu çağırır
-- ---------------------------------------------------------------------
create function private.trigger_notification_sender()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  select s.decrypted_secret into v_url
  from vault.decrypted_secrets s
  where s.name = 'bildirim_proje_url'
  limit 1;

  select s.decrypted_secret into v_secret
  from vault.decrypted_secrets s
  where s.name = 'bildirim_cron_secret'
  limit 1;

  if coalesce(btrim(v_url), '') = '' or coalesce(btrim(v_secret), '') = '' then
    return;
  end if;

  perform private.request_notification_sender(v_url, v_secret);
end;
$$;

revoke execute on function private.request_notification_sender(text, text)
  from public, anon, authenticated, service_role;
revoke execute on function private.trigger_notification_sender()
  from public, anon, authenticated, service_role;

comment on function private.request_notification_sender(text, text) is
  'Kuyrukta alınabilir iş varsa send-notifications Edge Function''ını pg_net ile çağırır. '
  'Adres ya da sır boşsa/iş yoksa istek atmaz.';
comment on function private.trigger_notification_sender() is
  'Cron girişi: Vault''tan bildirim_proje_url ve bildirim_cron_secret okur; biri yoksa sessizce döner.';

-- ---------------------------------------------------------------------
-- Zamanlanmış iş (UTC; aynı adla yeniden çağrı günceller)
-- ---------------------------------------------------------------------
select cron.schedule('bildirim-gonder', '* * * * *',
                     'select private.trigger_notification_sender()');
