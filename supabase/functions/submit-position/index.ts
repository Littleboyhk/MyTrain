import { corsHeaders, json } from "../_shared/cors.ts";
import { admin } from "../_shared/supabaseAdmin.ts";
import {
  allowRateLimit,
  isIsoDate,
  requestFingerprint,
  TRAIN_NUMBER,
  validAnonId,
} from "../_shared/security.ts";
import { buildRouteFromRailRadar, corridorCheck } from "../_shared/journey_match.ts";

// POST { train_number, journey_date, lat, lng, accuracy, source, anon_id }
// source: 'cell' | 'gps'
//
// Privacy: we HMAC the client's rotating anon_id with a server salt and store
// ONLY the resulting hash. The raw anon_id is never persisted, so location
// history can't be tied back to a device/account.
const SALT = Deno.env.get("POSITION_HASH_SALT") ?? "";

async function hmac(salt: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(salt),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const b = await req.json();
    const { train_number, journey_date, lat, lng, accuracy, source, anon_id } = b;

    if (typeof train_number !== "string" || !TRAIN_NUMBER.test(train_number.trim())) {
      return json({ error: "valid train_number required" }, 400);
    }
    if (!isIsoDate(journey_date)) {
      return json({ error: "journey_date must be a real YYYY-MM-DD date" }, 400);
    }
    if (!validAnonId(anon_id) || !SALT) {
      return json({ error: "anonymous contributor identity unavailable" }, 503);
    }
    if (typeof lat !== "number" || typeof lng !== "number" ||
        !Number.isFinite(lat) || !Number.isFinite(lng) ||
        lat < 6 || lat > 38 || lng < 68 || lng > 98) {
      return json({ error: "invalid lat/lng" }, 400);
    }
    if (accuracy !== undefined && accuracy !== null &&
        (typeof accuracy !== "number" || !Number.isFinite(accuracy) ||
          accuracy < 0 || accuracy > 1000)) {
      return json({ error: "invalid accuracy" }, 400);
    }

    const db = admin();
    if (!await allowRateLimit(
      db,
      "submit-position",
      await requestFingerprint(req),
      30,
      60,
    )) {
      return json({ error: "too many position submissions" }, 429);
    }

    // The client can fabricate both coordinates and the source label. Validate
    // against route geometry already cached by the tracking flow before the
    // point can influence the public median.
    const { data: cachedRoute, error: routeError } = await db
      .from("railradar_cache")
      .select("response_json, expires_at")
      .eq("cache_key", `route_detail:${train_number.trim()}`)
      .maybeSingle();
    if (routeError || !cachedRoute ||
        new Date(cachedRoute.expires_at).getTime() <= Date.now()) {
      return json({ error: "route validation is temporarily unavailable" }, 503);
    }
    const corridor = corridorCheck(
      buildRouteFromRailRadar(cachedRoute.response_json),
      lat,
      lng,
      typeof accuracy === "number" ? accuracy : null,
    );
    if (corridor.unknown || !corridor.insideCorridor) {
      return json({ error: "position is outside the train route" }, 400);
    }

    const src = source === "gps" ? "gps" : "cell";
    const userHash = await hmac(
      SALT,
      `${train_number.trim()}:${journey_date}:${anon_id}`,
    );

    const { error } = await db.from("crowd_positions").insert({
      train_number: train_number.trim(),
      journey_date,
      lat,
      lng,
      accuracy: typeof accuracy === "number" ? accuracy : null,
      source: src,
      user_hash: userHash,
    });
    if (error) throw error;

    return json({ ok: true });
  } catch (err) {
    return json({ error: String(err) }, 500);
  }
});
