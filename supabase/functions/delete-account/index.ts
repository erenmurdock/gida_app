// delete-account: oturumdaki kullanıcının KENDİ hesabını siler (Aşama 8a).
//
// Akış:
//   1. Authorization: Bearer <kullanıcı access token'ı> zorunlu.
//   2. Token Auth sunucusunda doğrulanır (auth.getUser). Silinecek kullanıcı
//      id'si YALNIZCA buradan gelir; istek gövdesi okunmaz.
//   3. account_deletion_check RPC'si (GC002 aktif sipariş, GC003 tek sahip).
//   4. auth admin API ile kullanıcı silinir. public.users ve bağlı veriler
//      FK'lerle; aynı kontrol public.users BEFORE DELETE trigger'ında da var.
//
// Gizli anahtar yalnızca fonksiyon ortamında durur (Supabase kendisi verir):
//   SUPABASE_SECRET_KEYS      : JSON sözlük, {"default": "sb_secret_..."}
//   SUPABASE_SERVICE_ROLE_KEY : eski anahtar (yedek)
// İstemciye, yanıta ya da loga asla yazılmaz.
//
// Kapıdaki JWT kontrolü kapalıdır (config.toml: verify_jwt = false);
// doğrulama burada yapılır.
//
// Yanıtlar (JSON):
//   200 {"ok": true}
//   401 {"code": "GC001", ...}            oturum yok / token geçersiz
//   405 {"code": "yontem", ...}           POST değil
//   409 {"code": "GC002" | "GC003", "detail": {...}}
//   500 {"code": "silme_basarisiz" | "yapilandirma", ...}

import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

type Engel = { code: string; message: string; detail: unknown };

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

function detayCoz(details: unknown): unknown {
  if (typeof details !== "string") return details ?? null;
  try {
    return JSON.parse(details);
  } catch {
    return null;
  }
}

/// Silmeyi engelleyen bir kural varsa onu, yoksa null döndürür.
/// Beklenmeyen hata (ağ, yetki) fırlatılır.
async function engelBul(admin: SupabaseClient, userId: string): Promise<Engel | null> {
  const { error } = await admin.rpc("account_deletion_check", { p_user_id: userId });
  if (!error) return null;
  if (error.code === "GC002" || error.code === "GC003") {
    return { code: error.code, message: error.message, detail: detayCoz(error.details) };
  }
  throw new Error(`account_deletion_check: ${error.code ?? "?"}`);
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return yanit(405, { code: "yontem", message: "Yalnızca POST." });
  }

  const url = Deno.env.get("SUPABASE_URL");
  const anahtar = gizliAnahtar();
  if (!url || !anahtar) {
    console.error("delete-account: SUPABASE_URL ya da gizli anahtar ortamda yok");
    return yanit(500, { code: "yapilandirma", message: "Sunucu yapılandırması eksik." });
  }

  const baslik = req.headers.get("Authorization") ?? "";
  const token = /^Bearer\s+(.+)$/i.exec(baslik)?.[1]?.trim();
  if (!token) {
    return yanit(401, { code: "GC001", message: "Oturum açılmamış." });
  }

  const admin = createClient(url, anahtar, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });

  const { data: kimlik, error: kimlikHata } = await admin.auth.getUser(token);
  const userId = kimlik?.user?.id;
  if (kimlikHata || !userId) {
    return yanit(401, { code: "GC001", message: "Oturum geçersiz ya da süresi dolmuş." });
  }

  try {
    const engel = await engelBul(admin, userId);
    if (engel) return yanit(409, engel);

    const { error: silHata } = await admin.auth.admin.deleteUser(userId);
    if (silHata) {
      // Kontrolden sonra sipariş açılmış olabilir: trigger silmeyi durdurur,
      // Auth genel bir veritabanı hatası döndürür. Nedeni yeniden sor.
      const sonradan = await engelBul(admin, userId);
      if (sonradan) return yanit(409, sonradan);
      console.error(`delete-account: silinemedi (${silHata.status ?? "?"})`);
      return yanit(500, { code: "silme_basarisiz", message: "Hesap silinemedi." });
    }
  } catch (e) {
    console.error(`delete-account: ${e instanceof Error ? e.message : "beklenmeyen hata"}`);
    return yanit(500, { code: "silme_basarisiz", message: "Hesap silinemedi." });
  }

  return yanit(200, { ok: true });
});
