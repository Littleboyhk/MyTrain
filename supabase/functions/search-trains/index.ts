import { corsHeaders, json } from "../_shared/cors.ts";
import { admin } from "../_shared/supabaseAdmin.ts";
import {
  cachedCall,
  ISO_DATE,
  normalizeError,
  RailKitError,
  rk,
  toRailkitDate,
  TTL,
} from "../_shared/railkit.ts";
import { requestFingerprint } from "../_shared/security.ts";

// POST { from: "KYJ", to: "SBC", date?: "YYYY-MM-DD" }
// -> { data, cached, usage }
//
// Cache-first (1h per route/date pair). The RailKit key never leaves the server.
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  try {
    // deno-lint-ignore no-explicit-any
    const body: any = await req.json().catch(() => ({}));
    const from = String(body.from ?? "").trim().toUpperCase();
    const to = String(body.to ?? "").trim().toUpperCase();
    const date = body.date ? String(body.date).trim() : undefined;

    if (!from || !to) {
      return json(
        { error: "from and to station codes are required", code: "validation" },
        400,
      );
    }
    if (date && !ISO_DATE.test(date)) {
      return json(
        { error: "date must be YYYY-MM-DD", code: "validation" },
        400,
      );
    }

    // The current REST API accepts the optional date as DD-MM-YYYY. Include the
    // converted value in the cache key so one journey date cannot reuse another's
    // date-specific result.
    const rkDate = date ? toRailkitDate(date) : undefined;
    const res = await cachedCall({
      db: admin(),
      method: "search",
      cacheKey: `search:${from}:${to}:${rkDate ?? "all"}`,
      ttlSeconds: TTL.search,
      requestKey: await requestFingerprint(req),
      run: () => rk.search(from, to, rkDate),
    });
    return json(res);
  } catch (err) {
    const e = err instanceof RailKitError ? err : normalizeError(err);
    return json({ error: e.message, code: e.code }, e.status);
  }
});
