import { corsHeaders, json } from "../_shared/cors.ts";
import { admin } from "../_shared/supabaseAdmin.ts";
import {
  cachedCall,
  normalizeError,
  RailKitError,
  rk,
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
    const stationCode = String(body.station_code ?? body.stationCode ?? "")
      .trim().toUpperCase();
    const hours = body.hours == null ? 2 : Number(body.hours);

    if (!stationCode) {
      return json(
        { error: "station_code is required", code: "validation" },
        400,
      );
    }
    if (!Number.isInteger(hours) || ![2, 4, 8].includes(hours)) {
      return json({
        error: "hours must be one of 2, 4, or 8",
        code: "validation",
      }, 400);
    }

    const res = await cachedCall({
      db: admin(),
      method: "live_at_station",
      cacheKey: `live_at_station:${stationCode}:${hours}`,
      ttlSeconds: TTL.liveAtStation,
      requestKey: await requestFingerprint(req),
      run: () => rk.liveAtStation(stationCode, hours),
    });
    return json(res);
  } catch (err) {
    const e = err instanceof RailKitError ? err : normalizeError(err);
    return json({ error: e.message, code: e.code }, e.status);
  }
});
