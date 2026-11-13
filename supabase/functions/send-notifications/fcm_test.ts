import {
  assert,
  assertEquals,
  assertFalse,
  assertThrows,
} from "jsr:@std/assert@1";
import {
  buildFcmMessage,
  classifyFcmResponse,
  decideOutcome,
  parseServiceAccount,
  stringifyData,
  timingSafeEqualStr,
  type TokenSonucu,
  ttlSeconds,
} from "./fcm.ts";
import { createJwt } from "./google_auth.ts";

const hataGovdesi = (
  status: string,
  errorCode?: string,
  ekstra: unknown[] = [],
  message = "x",
) => ({
  error: {
    status,
    message,
    details: [
      ...(errorCode
        ? [{
          "@type": "type.googleapis.com/google.firebase.fcm.v1.FcmError",
          errorCode,
        }]
        : []),
      ...ekstra,
    ],
  },
});

Deno.test("stringifyData: değerler string, null atlanır, ayrılmış anahtarlar atlanır", () => {
  const d = stringifyData({
    tur: "paket_cikti",
    sayi: 5,
    acik: true,
    nesne: { a: 1 },
    dizi: [1, "b"],
    bos: null,
    yok: undefined,
    from: "x",
    notification: "x",
    message_type: "x",
    "google.c.a": "x",
    "gcm.n": "x",
  });
  assertEquals(d, {
    tur: "paket_cikti",
    sayi: "5",
    acik: "true",
    nesne: '{"a":1}',
    dizi: '[1,"b"]',
  });
  assertEquals(stringifyData(null), {});
});

Deno.test("ttlSeconds: aşağı yuvarlar, negatif 0", () => {
  const now = new Date("2026-11-14T10:00:00Z");
  assertEquals(ttlSeconds("2026-11-14T10:00:30.900Z", now), 30);
  assertEquals(ttlSeconds("2026-11-14T09:00:00Z", now), 0);
  assertEquals(ttlSeconds("geçersiz", now), 0);
});

Deno.test("buildFcmMessage: biçim", () => {
  const now = new Date("2026-11-14T10:00:00Z");
  const m = buildFcmMessage(
    {
      baslik: "Moda Fırını",
      govde: "Sürpriz paket açtı",
      tur: "teslim_hatirlatma",
      veri: { tur: "teslim_hatirlatma", rota: "/order/1", n: 3 },
      gecerlilik_sonu: "2026-11-14T10:30:00Z",
    },
    "tok",
    now,
  );
  assertEquals(m, {
    message: {
      token: "tok",
      notification: { title: "Moda Fırını", body: "Sürpriz paket açtı" },
      data: { tur: "teslim_hatirlatma", rota: "/order/1", n: "3" },
      android: {
        priority: "high",
        ttl: "1800s",
        notification: { channel_id: "teslim_hatirlatma" },
      },
      apns: {
        headers: {
          "apns-expiration": String(Date.parse("2026-11-14T10:30:00Z") / 1000),
          "apns-priority": "10",
        },
      },
    },
  });
});

Deno.test("classifyFcmResponse: tablo", () => {
  const sinif = (s: number, b: unknown) => classifyFcmResponse(s, b);

  assertEquals(sinif(200, { name: "projects/p/messages/1" }).sinif, "basari");

  const unreg = sinif(404, hataGovdesi("NOT_FOUND", "UNREGISTERED"));
  assertEquals([unreg.sinif, unreg.kod, unreg.durdur], [
    "gecersiz_token",
    "fcm:UNREGISTERED",
    false,
  ]);
  assertEquals(sinif(404, null).sinif, "gecersiz_token");
  assertEquals(
    sinif(403, hataGovdesi("PERMISSION_DENIED", "SENDER_ID_MISMATCH")).sinif,
    "gecersiz_token",
  );

  const tokenIhlali = {
    "@type": "type.googleapis.com/google.rpc.BadRequest",
    fieldViolations: [{ field: "message.token", description: "bad" }],
  };
  assertEquals(
    sinif(
      400,
      hataGovdesi("INVALID_ARGUMENT", "INVALID_ARGUMENT", [tokenIhlali]),
    ).sinif,
    "gecersiz_token",
  );

  const yukIhlali = {
    "@type": "type.googleapis.com/google.rpc.BadRequest",
    fieldViolations: [{ field: "message.data", description: "bad" }],
  };
  const istek = sinif(
    400,
    hataGovdesi("INVALID_ARGUMENT", "INVALID_ARGUMENT", [yukIhlali]),
  );
  assertEquals([istek.sinif, istek.durdur], ["istek", false]);

  // İhlal bilgisi yoksa mesaja bakılır.
  assertEquals(
    sinif(
      400,
      hataGovdesi(
        "INVALID_ARGUMENT",
        undefined,
        [],
        "The registration token is not a valid FCM registration token",
      ),
    ).sinif,
    "gecersiz_token",
  );
  assertEquals(
    sinif(400, hataGovdesi("INVALID_ARGUMENT", undefined, [], "Bad payload"))
      .sinif,
    "istek",
  );
  assertEquals(sinif(400, null).sinif, "istek");

  for (const durum of [401, 403]) {
    const c = sinif(durum, hataGovdesi("UNAUTHENTICATED"));
    assertEquals([c.sinif, c.durdur], ["yapilandirma", true]);
  }
  assertEquals(sinif(401, null).kod, "fcm:http_401");
  const tpa = sinif(
    401,
    hataGovdesi("UNAUTHENTICATED", "THIRD_PARTY_AUTH_ERROR"),
  );
  assertEquals([tpa.sinif, tpa.durdur], ["yapilandirma", true]);

  const kota = sinif(429, hataGovdesi("RESOURCE_EXHAUSTED", "QUOTA_EXCEEDED"));
  assertEquals([kota.sinif, kota.durdur], ["gecici", true]);
  assertEquals(sinif(429, null).durdur, true);

  const k = sinif(503, hataGovdesi("UNAVAILABLE", "UNAVAILABLE"));
  assertEquals([k.sinif, k.kod, k.durdur], [
    "gecici",
    "fcm:UNAVAILABLE",
    false,
  ]);
  assertEquals(sinif(500, "çöp").kod, "fcm:http_500");
});

Deno.test("classifyFcmResponse: serbest metin koda sızmaz", () => {
  const c = classifyFcmResponse(500, hataGovdesi("X", "bir token metni abc"));
  assertEquals(c.kod, "fcm:http_500");
});

const s = (
  sinif: TokenSonucu["sinif"],
  token: string,
  kod = "fcm:X",
  durdur = false,
): TokenSonucu => ({
  sinif,
  token,
  kod,
  durdur,
});

Deno.test("decideOutcome", () => {
  let k = decideOutcome([s("gecersiz_token", "a"), s("basari", "b")]);
  assertEquals([k.sonuc, k.hata, k.gecersizTokenlar], ["gonderildi", null, [
    "a",
  ]]);

  k = decideOutcome([s("gecersiz_token", "a"), s("gecersiz_token", "b")]);
  assertEquals([k.sonuc, k.gecersizTokenlar], ["cihaz_yok", ["a", "b"]]);

  k = decideOutcome([]);
  assertEquals([k.sonuc, k.gecersizTokenlar], ["cihaz_yok", []]);

  k = decideOutcome([
    s("gecici", "a", "fcm:UNAVAILABLE"),
    s("gecersiz_token", "b"),
  ]);
  assertEquals([k.sonuc, k.hata, k.gecersizTokenlar], [
    "hata",
    "fcm:UNAVAILABLE",
    ["b"],
  ]);

  k = decideOutcome([
    s("gecici", "a", "ag"),
    s("gecici", "b", "ag"),
    s("istek", "c", "fcm:http_400"),
  ]);
  assertEquals(k.hata, "ag,fcm:http_400");
  assertFalse(k.hata!.includes("a,"));

  k = decideOutcome([s("yapilandirma", "a", "fcm:http_401", true)]);
  assertEquals([k.sonuc, k.durdur], ["hata", true]);
});

Deno.test("parseServiceAccount: ham JSON, base64, kaçışlı satır sonu, hatalar", () => {
  const nesne = {
    project_id: "proje",
    client_email: "a@proje.iam.gserviceaccount.com",
    private_key:
      "-----BEGIN PRIVATE KEY-----\\nAAA\\n-----END PRIVATE KEY-----\\n",
  };
  const json = JSON.stringify(nesne);
  const beklenen = {
    project_id: "proje",
    client_email: "a@proje.iam.gserviceaccount.com",
    private_key:
      "-----BEGIN PRIVATE KEY-----\nAAA\n-----END PRIVATE KEY-----\n",
  };
  assertEquals(parseServiceAccount(json), beklenen);
  assertEquals(parseServiceAccount("  " + json + "\n"), beklenen);
  assertEquals(parseServiceAccount(btoa(json)), beklenen);

  assertThrows(() => parseServiceAccount(undefined));
  assertThrows(() => parseServiceAccount("   "));
  assertThrows(() => parseServiceAccount("{bozuk"));
  assertThrows(() => parseServiceAccount("!!!base64degil!!!"));
  assertThrows(() => parseServiceAccount(JSON.stringify({ project_id: "p" })));
  // Hata mesajı içerik sızdırmaz.
  try {
    parseServiceAccount('{"project_id":"gizli-proje"');
  } catch (e) {
    assertFalse((e as Error).message.includes("gizli-proje"));
  }
});

Deno.test("timingSafeEqualStr", async () => {
  assert(await timingSafeEqualStr("sir", "sir"));
  assertFalse(await timingSafeEqualStr("sir", "sIr"));
  assertFalse(await timingSafeEqualStr("sir", "sir2"));
  assertFalse(await timingSafeEqualStr("", "sir"));
  assert(await timingSafeEqualStr("", ""));
});

function b64(bayt: Uint8Array): string {
  let t = "";
  for (const b of bayt) t += String.fromCharCode(b);
  return btoa(t);
}
function b64urlCoz(s: string): Uint8Array<ArrayBuffer> {
  const std = s.replaceAll("-", "+").replaceAll("_", "/");
  return Uint8Array.from(
    atob(std + "=".repeat((4 - (std.length % 4)) % 4)),
    (c) => c.charCodeAt(0),
  );
}

Deno.test("createJwt: RS256 imzası test anahtarıyla doğrulanır", async () => {
  const cift = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(
    await crypto.subtle.exportKey("pkcs8", cift.privateKey),
  );
  const pem = `-----BEGIN PRIVATE KEY-----\n${
    b64(der).match(/.{1,64}/g)!.join("\n")
  }\n-----END PRIVATE KEY-----\n`;
  const sa = parseServiceAccount(
    JSON.stringify({
      project_id: "p",
      client_email: "a@p.iam.gserviceaccount.com",
      private_key: pem,
    }),
  );

  const jwt = await createJwt(sa, 1_800_000_000);
  const [baslik, yuk, imza] = jwt.split(".");
  assertEquals(JSON.parse(new TextDecoder().decode(b64urlCoz(baslik))), {
    alg: "RS256",
    typ: "JWT",
  });
  assertEquals(JSON.parse(new TextDecoder().decode(b64urlCoz(yuk))), {
    iss: "a@p.iam.gserviceaccount.com",
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: 1_800_000_000,
    exp: 1_800_003_600,
  });
  const gecerli = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    cift.publicKey,
    b64urlCoz(imza),
    new TextEncoder().encode(`${baslik}.${yuk}`),
  );
  assert(gecerli);
});
