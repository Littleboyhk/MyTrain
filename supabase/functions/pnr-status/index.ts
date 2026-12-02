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

// RailKit's raw PNR response can contain booking metadata and passenger
// identifiers that the Flutter mapper does not need. Keep only the fields used
// to render train identity, journey timing, chart state and berth status.
// This is applied both on cache misses and to legacy cached rows before return.
function record(value: unknown): Record<string, unknown> {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : {};
}

function text(value: unknown, max = 120): string | null {
  if (typeof value !== "string" && typeof value !== "number") return null;
  const s = String(value).trim();
  return s === "" ? null : s.slice(0, max);
}

function first(...values: unknown[]): unknown {
  return values.find((value) => value !== null && value !== undefined && value !== "");
}

function stationRef(value: unknown): unknown {
  if (typeof value === "string" || typeof value === "number") return text(value);
  const m = record(value);
  const code = text(first(m.code, m.stationCode, m.station_code));
  const name = text(first(m.name, m.stationName, m.station_name));
  return code || name ? { ...(code ? { code } : {}), ...(name ? { name } : {}) } : null;
}

function allocation(value: unknown): unknown {
  if (typeof value === "string") return text(value, 100);
  const m = record(value);
  const out: Record<string, string> = {};
  for (const key of ["status", "coach", "coachId", "berthNo", "berth_no", "berthCode", "berth_code", "berthType", "details", "detail"]) {
    const v = text(m[key], 100);
    if (v) out[key] = v;
  }
  return Object.keys(out).length === 0 ? null : out;
}

function sanitizePnrPayload(payload: unknown): Record<string, unknown> {
  const root = record(payload);
  const train = record(root.train);
  const journey = record(root.journey);
  const chart = record(root.chart);
  const trainNumber = text(first(
    train.number,
    train.train_number,
    train.trainNumber,
    root.train_number,
    root.trainNumber,
  ));
  const trainName = text(first(train.name, train.train_name, root.train_name, root.trainName));
  const boarding = stationRef(first(
    journey.boardingPoint,
    journey.boarding_point,
    journey.source,
    root.boarding_point,
    root.source,
  ));
  const destination = stationRef(first(
    journey.destination,
    journey.reservation_upto,
    root.reservation_upto,
    root.destination,
  ));
  const passengers = Array.isArray(root.passengers)
    ? root.passengers.slice(0, 20).map((value) => {
      const p = record(value);
      return {
        booking: allocation(p.booking ?? p.booking_status),
        current: allocation(p.current ?? p.current_status),
      };
    })
    : [];

  return {
    pnr: text(root.pnr, 20),
    train: {
      ...(trainNumber ? { number: trainNumber } : {}),
      ...(trainName ? { name: trainName } : {}),
    },
    journey: {
      ...(text(first(journey.class, journey.journey_class, root.class, root.travel_class))
        ? { class: text(first(journey.class, journey.journey_class, root.class, root.travel_class)) }
        : {}),
      ...(boarding ? { boardingPoint: boarding, source: boarding } : {}),
      ...(destination ? { destination, reservation_upto: destination } : {}),
      ...(text(first(journey.dateOfJourney, journey.journey_date, journey.doj, root.journey_date))
        ? { dateOfJourney: text(first(journey.dateOfJourney, journey.journey_date, journey.doj, root.journey_date)) }
        : {}),
      ...(text(first(journey.arrivalDate, journey.arrival_date, root.arrival_date))
        ? { arrivalDate: text(first(journey.arrivalDate, journey.arrival_date, root.arrival_date)) }
        : {}),
    },
    chart: {
      ...(text(first(chart.status, root.chart_status, root.chartStatus, root.chart_prepared))
        ? { status: text(first(chart.status, root.chart_status, root.chartStatus, root.chart_prepared)) }
        : {}),
    },
    passengers,
  };
}

// POST { pnr: "1234567890" } -> { data, cached, usage }
//
// Cached 12min: PNR status changes slowly, and repeat taps must not burn quota.
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  try {
    // deno-lint-ignore no-explicit-any
    const body: any = await req.json().catch(() => ({}));
    const pnr = String(body.pnr ?? "").trim();
    if (!/^\d{10}$/.test(pnr)) {
      return json(
        { error: "pnr must be a 10-digit number", code: "validation" },
        400,
      );
    }

    const db = admin();
    const res = await cachedCall({
      db,
      method: "pnr",
      cacheKey: `pnr:${pnr}`,
      ttlSeconds: TTL.pnr,
      requestKey: await requestFingerprint(req),
      run: async () => sanitizePnrPayload(await rk.pnr(pnr)),
    });
    const safe = sanitizePnrPayload(res.data);
    // Replace legacy raw cache entries as soon as they are encountered.
    if (res.cached) {
      await db.from("railkit_cache")
        .update({ response_json: safe })
        .eq("cache_key", `pnr:${pnr}`);
    }
    return json({ ...res, data: safe });
  } catch (err) {
    const e = err instanceof RailKitError ? err : normalizeError(err);
    return json({ error: e.message, code: e.code }, e.status);
  }
});
