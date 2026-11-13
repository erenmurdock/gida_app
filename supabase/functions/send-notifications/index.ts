// send-notifications: bildirim kuyruğunu boşaltan postacı (B2b).
//
// Akış: pg_cron (her dakika, kuyrukta iş varsa) → private.trigger_notification_sender
// → pg_net POST → bu fonksiyon → claim_notifications → FCM HTTP v1 →
// complete_notification.
//
// Ortam (Edge Function secrets):
//   BILDIRIM_CRON_SECRET      : cron ile paylaşılan sır (başlık x-bildirim-secret;
//                               Vault'taki bildirim_cron_secret ile AYNI değer)
//   FIREBASE_SERVICE_ACCOUNT  : servis hesabı JSON'u (ham ya da base64)
//   SUPABASE_URL, SUPABASE_SECRET_KEYS / SUPABASE_SERVICE_ROLE_KEY : Supabase verir
// Hiçbiri yanıta ya da loga yazılmaz. verify_jwt kapalıdır (config.toml);
// kapı x-bildirim-secret'tır.
//
// Yanıtlar (JSON):
//   200 {alinan, gonderildi, hata, cihaz_yok, suresi_doldu}
//   401 {"code": "yetkisiz"}   405 {"code": "yontem"}
//   500 {"code": "yapilandirma" | "oauth" | "claim"}

import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import {
  buildFcmMessage,
  classifyFcmResponse,
  decideOutcome,
  type Is,
  parseServiceAccount,
  type ServisHesabi,
  timingSafeEqualStr,
  type TokenSonucu,
} from "./fcm.ts";
import { clearAccessTokenCache, getAccessToken } from "./google_auth.ts";

const PARTI = 50;
const ESZAMANLI = 8;
const BUTCE_MS = 60_000;
const ISTEK_ZAMAN_ASIMI_MS = 10_000;
/// Kilit 2 dk; sonuç kilit dolmadan yazılsın diye bu süreden sonra token denenmez.
const IS_SURESI_MS = 90_000;

type Sonuc = "gonderildi" | "hata" | "cihaz_yok" | "suresi_doldu";
type Sayac = { alinan: number } & Record<Sonuc, number>;

function yanit(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

function gizliAnahtar(): string | null {
  const ham = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (ham) {
    try {
      const sozluk = JSON.parse(ham) as Record<string, unknown>;
      const anahtar = sozluk["default"] ?? Object.values(sozluk)[0];
      if (typeof anahtar === "string" && anahtar !== "") return anahtar;
    } catch {
      // Bozuk JSON: eski anahtara düş.
    }
  }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? null;
}

async function tekTokenGonder(
  sa: ServisHesabi,
  is: Is,
  token: string,
): Promise<TokenSonucu> {
  try {
    const erisim = await getAccessToken(sa);
    const r = await fetch(
      `https://fcm.googleapis.com/v1/projects/${
        encodeURIComponent(sa.project_id)
      }/messages:send`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${erisim}`,
        },
        body: JSON.stringify(buildFcmMessage(is, token, new Date())),
        signal: AbortSignal.timeout(ISTEK_ZAMAN_ASIMI_MS),
      },
    );
    let govde: unknown = null;
    try {
      govde = await r.json();
    } catch {
      // Gövde yok/bozuk: yalnızca durum koduna bakılır.
    }
    if (r.status === 401) clearAccessTokenCache();
    return { ...classifyFcmResponse(r.status, govde), token };
  } catch {
    // Ağ, zaman aşımı ya da OAuth hatası: geçici.
    return { sinif: "gecici", kod: "ag", durdur: false, token };
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return yanit(405, { code: "yontem", message: "Yalnızca POST." });
  }

  const beklenenSir = Deno.env.get("BILDIRIM_CRON_SECRET");
  if (!beklenenSir) {
    console.error("send-notifications: BILDIRIM_CRON_SECRET yok");
    return yanit(500, {
      code: "yapilandirma",
      message: "Sunucu yapılandırması eksik.",
    });
  }
  const gelenSir = req.headers.get("x-bildirim-secret") ?? "";
  if (!(await timingSafeEqualStr(gelenSir, beklenenSir))) {
    return yanit(401, { code: "yetkisiz", message: "Yetkisiz." });
  }

  const url = Deno.env.get("SUPABASE_URL");
  const anahtar = gizliAnahtar();
  let sa: ServisHesabi;
  try {
    if (!url || !anahtar) {
      throw new Error("SUPABASE_URL ya da gizli anahtar yok");
    }
    sa = parseServiceAccount(Deno.env.get("FIREBASE_SERVICE_ACCOUNT"));
  } catch (e) {
    console.error(
      `send-notifications: yapılandırma: ${
        e instanceof Error ? e.message : "?"
      }`,
    );
    return yanit(500, {
      code: "yapilandirma",
      message: "Sunucu yapılandırması eksik.",
    });
  }

  // Token claim'den ÖNCE: alınamazsa iş kilitlenip boşa beklemesin.
  try {
    await getAccessToken(sa);
  } catch (e) {
    console.error(
      `send-notifications: ${e instanceof Error ? e.message : "oauth"}`,
    );
    return yanit(500, {
      code: "oauth",
      message: "FCM erişim token'ı alınamadı.",
    });
  }

  const admin: SupabaseClient = createClient(url!, anahtar!, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });

  const baslangic = Date.now();
  const butcedeMi = () => Date.now() - baslangic < BUTCE_MS;
  const sayac: Sayac = {
    alinan: 0,
    gonderildi: 0,
    hata: 0,
    cihaz_yok: 0,
    suresi_doldu: 0,
  };
  let durdur = false;

  async function bitir(
    is: Is,
    sonuc: Sonuc,
    hata: string | null,
    gecersiz: string[],
  ): Promise<void> {
    const { data, error } = await admin.rpc("complete_notification", {
      p_id: is.id,
      p_kilit_id: is.kilit_id,
      p_sonuc: sonuc,
      p_hata: hata,
      p_gecersiz_tokenlar: gecersiz.length > 0 ? gecersiz : null,
    });
    if (error) {
      console.error(
        `send-notifications: is=${is.id} complete:${error.code ?? "?"}`,
      );
      return;
    }
    if (data === false) {
      // Kilit başkasına geçmiş: sonucu yazmadık.
      console.warn(
        `send-notifications: is=${is.id} kilit düşmüş, sonuç yazılmadı`,
      );
      return;
    }
    sayac[sonuc]++;
  }

  async function isle(is: Is, partiZamani: number): Promise<void> {
    if (new Date(is.gecerlilik_sonu).getTime() <= Date.now()) {
      await bitir(is, "suresi_doldu", null, []);
      return;
    }
    const sonuclar: TokenSonucu[] = [];
    for (const t of is.tokenlar ?? []) {
      if (Date.now() - partiZamani > IS_SURESI_MS) {
        sonuclar.push({
          sinif: "gecici",
          kod: "denenmedi",
          durdur: false,
          token: t.token,
        });
        break;
      }
      const s = await tekTokenGonder(sa, is, t.token);
      sonuclar.push(s);
      if (s.durdur) {
        durdur = true;
        break;
      }
    }
    const karar = decideOutcome(sonuclar);
    if (karar.durdur) durdur = true;
    console.log(
      `send-notifications: is=${is.id} sonuc=${karar.sonuc}${
        karar.hata ? ` ${karar.hata}` : ""
      }`,
    );
    await bitir(is, karar.sonuc, karar.hata, karar.gecersizTokenlar);
  }

  while (butcedeMi() && !durdur) {
    const { data, error } = await admin.rpc("claim_notifications", {
      p_limit: PARTI,
      p_kilit_suresi: "2 minutes",
    });
    if (error) {
      console.error(`send-notifications: claim:${error.code ?? "?"}`);
      return yanit(500, { code: "claim", message: "Kuyruk okunamadı." });
    }
    const isler = (data ?? []) as Is[];
    sayac.alinan += isler.length;
    const partiZamani = Date.now();

    let sira = 0;
    const isci = async () => {
      while (true) {
        // Başlamayan iş kilit düşünce yeniden alınır (deneme sayısı artmaz).
        if (!butcedeMi() || durdur || sira >= isler.length) return;
        const is = isler[sira++];
        try {
          await isle(is, partiZamani);
        } catch (e) {
          console.error(
            `send-notifications: is=${is.id} beklenmeyen: ${
              e instanceof Error ? e.name : "?"
            }`,
          );
        }
      }
    };
    await Promise.all(
      Array.from({ length: Math.min(ESZAMANLI, isler.length) }, isci),
    );

    if (isler.length < PARTI) break;
  }

  return yanit(200, sayac);
});
