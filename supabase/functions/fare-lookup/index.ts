import { corsHeaders, json } from "../_shared/cors.ts";
import { admin } from "../_shared/supabaseAdmin.ts";
import {
  cachedCall,
  ISO_DATE,
  normalizeError,
  RailKitError,
  rk,
  toRailkitDate,
  TRAIN_NO,
  TTL,
} from "../_shared/railkit.ts";
import { requestFingerprint } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  try {
    // deno-lint-ignore no-explicit-any
    const body: any = await req.json().catch(() => ({}));
    const trainNumber = String(body.train_number ?? body.trainNumber ?? "")
      .trim();
    const from = String(body.from ?? "").trim().toUpperCase();
    const to = String(body.to ?? "").trim().toUpperCase();
    const date = String(body.date ?? "").trim();
    const classCode = String(body.class_code ?? body.classCode ?? "3A").trim()
      .toUpperCase();
    const quota = String(body.quota ?? "GN").trim().toUpperCase();

    if (!TRAIN_NO.test(trainNumber)) {
      return json(
        { error: "valid train_number required", code: "validation" },
        400,
      );
    }
    if (!from || !to) {
      return json({
        error: "from and to station codes are required",
        code: "validation",
      }, 400);
    }
    if (!date || !ISO_DATE.test(date)) {
      return json(
        { error: "date must be YYYY-MM-DD", code: "validation" },
        400,
      );
    }

    const rkDate = toRailkitDate(date);
    const res = await cachedCall({
      db: admin(),
      method: "fare",
      cacheKey:
        `fare:${trainNumber}:${from}:${to}:${date}:${classCode}:${quota}`,
      ttlSeconds: TTL.fareLookup,
      requestKey: await requestFingerprint(req),
      run: () => rk.fareLookup(trainNumber, from, to, rkDate, classCode, quota),
    });
    return json(res);
  } catch (err) {
    const e = err instanceof RailKitError ? err : normalizeError(err);
    return json({ error: e.message, code: e.code }, e.status);
  }
});
