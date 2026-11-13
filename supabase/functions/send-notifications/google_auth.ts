// Google OAuth2 (servis hesabı, jwt-bearer) — yalnızca WebCrypto, dış paket yok.

import type { ServisHesabi } from "./fcm.ts";

const TOKEN_URL = "https://oauth2.googleapis.com/token";
export const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const YENILEME_PAYI_MS = 5 * 60 * 1000;

function base64Url(bayt: Uint8Array | string): string {
  const dizi = typeof bayt === "string" ? new TextEncoder().encode(bayt) : bayt;
  let s = "";
  for (const b of dizi) s += String.fromCharCode(b);
  return btoa(s).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const govde = pem
    .replace(/-----BEGIN [A-Z ]+-----/, "")
    .replace(/-----END [A-Z ]+-----/, "")
    .replace(/\s+/g, "");
  return Uint8Array.from(atob(govde), (c) => c.charCodeAt(0));
}

/// RS256 imzalı JWT (exp = iat + 1 saat).
export async function createJwt(
  sa: ServisHesabi,
  nowSec: number,
): Promise<string> {
  const anahtar = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const baslik = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const yuk = base64Url(
    JSON.stringify({
      iss: sa.client_email,
      scope: FCM_SCOPE,
      aud: TOKEN_URL,
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  );
  const imza = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    anahtar,
    new TextEncoder().encode(`${baslik}.${yuk}`),
  );
  return `${baslik}.${yuk}.${base64Url(new Uint8Array(imza))}`;
}

let onbellek: { token: string; bitis: number } | null = null;

export function clearAccessTokenCache(): void {
  onbellek = null;
}

/// Erişim token'ı; `expires_in − 5 dk`'ya kadar önbellekten. Hata mesajı sır içermez.
export async function getAccessToken(
  sa: ServisHesabi,
  nowMs: number = Date.now(),
): Promise<string> {
  if (onbellek && nowMs < onbellek.bitis) return onbellek.token;

  const jwt = await createJwt(sa, Math.floor(nowMs / 1000));
  const yanit = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!yanit.ok) {
    await yanit.body?.cancel();
    throw new Error(`oauth http_${yanit.status}`);
  }
  const json = await yanit.json() as {
    access_token?: unknown;
    expires_in?: unknown;
  };
  if (typeof json.access_token !== "string" || json.access_token === "") {
    throw new Error("oauth yanıtta access_token yok");
  }
  const sure = typeof json.expires_in === "number" ? json.expires_in : 3600;
  onbellek = {
    token: json.access_token,
    bitis: nowMs + Math.max(0, sure * 1000 - YENILEME_PAYI_MS),
  };
  return onbellek.token;
}
