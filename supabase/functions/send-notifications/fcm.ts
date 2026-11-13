// send-notifications: SAF parçalar (ağ ve ortam değişkeni yok; test edilebilir).

export type Token = { token: string; platform: string };

/// claim_notifications'ın döndürdüğü iş (notification_job).
export type Is = {
  id: string;
  kilit_id: string;
  user_id: string;
  tur: string;
  baslik: string;
  govde: string;
  veri: Record<string, unknown> | null;
  deneme_sayisi: number;
  gecerlilik_sonu: string;
  tokenlar: Token[] | null;
};

export type Sinif =
  | "basari"
  | "gecersiz_token"
  | "istek"
  | "yapilandirma"
  | "gecici";

export type Siniflandirma = {
  sinif: Sinif;
  /// Loglara ve son_hata'ya girebilen kısa kod (token/metin içermez).
  kod: string;
  /// true: aynı sorun her işte tekrarlanır (yapılandırma, kota); yeni işe başlanmaz.
  durdur: boolean;
};

export type TokenSonucu = Siniflandirma & { token: string };

export type Karar = {
  sonuc: "gonderildi" | "hata" | "cihaz_yok";
  hata: string | null;
  gecersizTokenlar: string[];
  durdur: boolean;
};

export type ServisHesabi = {
  project_id: string;
  client_email: string;
  private_key: string;
};

const AYRILMIS_ANAHTARLAR = new Set(["from", "notification", "message_type"]);

/// FCM `data` yalnızca string değer kabul eder.
export function stringifyData(
  veri: Record<string, unknown> | null | undefined,
): Record<string, string> {
  const cikti: Record<string, string> = {};
  for (const [anahtar, deger] of Object.entries(veri ?? {})) {
    if (deger === null || deger === undefined) continue;
    if (AYRILMIS_ANAHTARLAR.has(anahtar)) continue;
    if (anahtar.startsWith("google.") || anahtar.startsWith("gcm.")) continue;
    cikti[anahtar] = typeof deger === "string" ? deger : JSON.stringify(deger);
  }
  return cikti;
}

export function ttlSeconds(gecerlilikSonu: string | Date, now: Date): number {
  const fark = new Date(gecerlilikSonu).getTime() - now.getTime();
  if (!Number.isFinite(fark)) return 0;
  return Math.max(0, Math.floor(fark / 1000));
}

export function buildFcmMessage(
  job: Pick<Is, "baslik" | "govde" | "veri" | "tur" | "gecerlilik_sonu">,
  token: string,
  now: Date,
): { message: Record<string, unknown> } {
  const bitis = new Date(job.gecerlilik_sonu).getTime();
  return {
    message: {
      token,
      notification: { title: job.baslik, body: job.govde },
      data: stringifyData(job.veri),
      android: {
        priority: "high",
        ttl: `${ttlSeconds(job.gecerlilik_sonu, now)}s`,
        notification: { channel_id: job.tur },
      },
      apns: {
        headers: {
          "apns-expiration": String(Math.floor(bitis / 1000)),
          "apns-priority": "10",
        },
      },
    },
  };
}

type FcmHata = {
  status?: unknown;
  message?: unknown;
  details?: unknown;
};

function hataKodu(g: unknown): string | null {
  // Yalnızca BÜYÜK_HARF kodları kabul edilir: serbest metin loga/son_hata'ya girmesin.
  return typeof g === "string" && /^[A-Z][A-Z0-9_]{0,39}$/.test(g) ? g : null;
}

/// FCM HTTP v1 yanıtını sınıflandırır. `body` ayrıştırılmış JSON ya da null.
export function classifyFcmResponse(
  status: number,
  body: unknown,
): Siniflandirma {
  if (status >= 200 && status < 300) {
    return { sinif: "basari", kod: "ok", durdur: false };
  }

  const hata = ((body as { error?: FcmHata } | null)?.error ?? {}) as FcmHata;
  const detaylar = Array.isArray(hata.details)
    ? hata.details as Record<string, unknown>[]
    : [];

  let errorCode: string | null = null;
  const ihlalAlanlari: string[] = [];
  for (const d of detaylar) {
    if (d === null || typeof d !== "object") continue;
    errorCode ??= hataKodu(d["errorCode"]);
    const ihlaller = d["fieldViolations"];
    if (Array.isArray(ihlaller)) {
      for (const i of ihlaller) {
        const alan = (i as Record<string, unknown> | null)?.["field"];
        if (typeof alan === "string") ihlalAlanlari.push(alan);
      }
    }
  }
  const kod = `fcm:${errorCode ?? `http_${status}`}`;
  const sonuc = (sinif: Sinif, durdur = false): Siniflandirma => ({
    sinif,
    kod,
    durdur,
  });

  if (errorCode === "UNREGISTERED" || status === 404) {
    return sonuc("gecersiz_token");
  }
  if (errorCode === "SENDER_ID_MISMATCH") return sonuc("gecersiz_token");

  if (status === 400 || errorCode === "INVALID_ARGUMENT") {
    const mesaj = typeof hata.message === "string" ? hata.message : "";
    const tokenHatasi = ihlalAlanlari.length > 0
      ? ihlalAlanlari.some((a) => a === "message.token")
      : /registration token/i.test(mesaj);
    return tokenHatasi ? sonuc("gecersiz_token") : sonuc("istek");
  }

  if (
    status === 401 || status === 403 || errorCode === "THIRD_PARTY_AUTH_ERROR"
  ) {
    return sonuc("yapilandirma", true);
  }
  if (status === 429 || errorCode === "QUOTA_EXCEEDED") {
    return sonuc("gecici", true);
  }

  // 5xx ve tanınmayan her şey: geçici.
  return sonuc("gecici");
}

/// Bir işin token sonuçlarından complete_notification sonucunu çıkarır.
export function decideOutcome(sonuclar: TokenSonucu[]): Karar {
  const gecersizTokenlar = sonuclar.filter((s) => s.sinif === "gecersiz_token")
    .map((s) => s.token);
  const durdur = sonuclar.some((s) => s.durdur);

  if (sonuclar.some((s) => s.sinif === "basari")) {
    return { sonuc: "gonderildi", hata: null, gecersizTokenlar, durdur };
  }
  if (sonuclar.every((s) => s.sinif === "gecersiz_token")) {
    return { sonuc: "cihaz_yok", hata: null, gecersizTokenlar, durdur };
  }
  const kodlar: string[] = [];
  for (const s of sonuclar) {
    if (s.sinif !== "gecersiz_token" && !kodlar.includes(s.kod)) {
      kodlar.push(s.kod);
    }
  }
  return {
    sonuc: "hata",
    hata: kodlar.join(",").slice(0, 200),
    gecersizTokenlar,
    durdur,
  };
}

function utf8Base64Coz(b64: string): string {
  const ikili = atob(b64.replace(/\s+/g, ""));
  const bayt = Uint8Array.from(ikili, (c) => c.charCodeAt(0));
  return new TextDecoder().decode(bayt);
}

/// FIREBASE_SERVICE_ACCOUNT: ham JSON ya da base64(JSON). Hata mesajı içerik sızdırmaz.
export function parseServiceAccount(
  raw: string | null | undefined,
): ServisHesabi {
  const metin = (raw ?? "").trim();
  if (metin === "") throw new Error("servis hesabı boş");
  let nesne: Record<string, unknown>;
  try {
    const json = metin.startsWith("{") ? metin : utf8Base64Coz(metin);
    nesne = JSON.parse(json) as Record<string, unknown>;
  } catch {
    throw new Error("servis hesabı çözülemedi");
  }
  const { project_id, client_email, private_key } = nesne ?? {};
  if (
    typeof project_id !== "string" || project_id === "" ||
    typeof client_email !== "string" || client_email === "" ||
    typeof private_key !== "string" || private_key === ""
  ) {
    throw new Error(
      "servis hesabında project_id, client_email ya da private_key eksik",
    );
  }
  return {
    project_id,
    client_email,
    private_key: private_key.replaceAll("\\n", "\n"),
  };
}

/// Sabit zamanlı karşılaştırma: SHA-256 özetleri bayt bayt XOR'lanır
/// (uzunluk sızdırmaz).
export async function timingSafeEqualStr(
  a: string,
  b: string,
): Promise<boolean> {
  const enc = new TextEncoder();
  const [x, y] = await Promise.all([
    crypto.subtle.digest("SHA-256", enc.encode(a)),
    crypto.subtle.digest("SHA-256", enc.encode(b)),
  ]);
  const xa = new Uint8Array(x);
  const ya = new Uint8Array(y);
  let fark = 0;
  for (let i = 0; i < xa.length; i++) fark |= xa[i] ^ ya[i];
  return fark === 0;
}
