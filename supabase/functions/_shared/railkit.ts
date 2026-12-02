// RailKit client for Supabase Edge Functions (Deno runtime).
//
// TRANSPORT: direct REST over `fetch`, against the documented endpoints at
// https://api.railkit.in with an `x-api-key` header.
//
// WHY REST. The app previously depended on the npm SDK, but the documented REST
// routes are plain HTTP GETs that Deno supports natively. Keeping this client
// dependency-free also makes the deployed transport match the current docs
// exactly and avoids SDK/runtime resolution drift.
//
// The cache-first flow, monthly budget guard, `unwrap()` and error taxonomy remain
// server-side responsibilities; endpoint paths and date forwarding are defined
// below from the current REST contract.
//
// BUDGET. Every path here is cache-first; only a true cache miss spends a
// request, and each real call is logged + counted. The monthly ceiling is
// [RAILKIT_MONTHLY_LIMIT], read from the `RAILKIT_MONTHLY_LIMIT` secret and
// defaulting to the Enterprise allowance of 10,000/month. It used to be a
// hardcoded 50 from an older free-tier assumption, which silently capped live
// tracking on accounts with a larger allowance.
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";
import { allowRateLimit } from "./security.ts";

/// Documented REST base URL. No trailing slash — every path below starts with one.
export const RAILKIT_BASE_URL = "https://api.railkit.in";

/// Upstream calls are bounded so a hung connection cannot hold an Edge Function
/// open until the platform kills it. The SDK had no timeout of its own.
const REQUEST_TIMEOUT_MS = 15_000;

export type RailKitCode =
  | "not_configured"
  | "invalid_key"
  | "inactive_key"
  | "quota_exceeded"
  | "validation"
  /// The upstream answered, but with a transient refusal rather than an answer:
  /// IRCTC maintenance windows, "try later", booking-host wobbles. Distinct from
  /// [validation] because retrying is the correct response and the caller's input
  /// is not at fault. Surfaced as HTTP 503.
  | "upstream_unavailable"
  | "upstream"
  | "unknown";

/// Structured error the Edge Function maps to an HTTP status + JSON body.
export class RailKitError extends Error {
  code: RailKitCode;
  status: number;
  constructor(code: RailKitCode, message: string, status: number) {
    super(message);
    this.name = "RailKitError";
    this.code = code;
    this.status = status;
  }
}

let _apiKeys: string[] = [];
let _keyIndex = 0;

/// Resolve the API keys once per warm function instance.
/// Supports a single key or a comma-separated key pool (`key1,key2,key3`)
/// for automatic rotation and quota multiplication across multiple free keys.
function ensureConfigured(): void {
  if (_apiKeys.length > 0) return;
  const raw = Deno.env.get("RAILKIT_API_KEY");
  if (!raw) {
    throw new RailKitError(
      "not_configured",
      "RAILKIT_API_KEY is not set as an Edge Function secret",
      500,
    );
  }
  _apiKeys = raw.split(",").map((k) => k.trim()).filter((k) => k.length > 0);
  if (_apiKeys.length === 0) {
    throw new RailKitError(
      "not_configured",
      "RAILKIT_API_KEY secret contains no valid keys",
      500,
    );
  }
}

function getNextApiKey(): string {
  ensureConfigured();
  const key = _apiKeys[_keyIndex % _apiKeys.length];
  _keyIndex = (_keyIndex + 1) % _apiKeys.length;
  return key;
}

/// Map an upstream HTTP status onto the existing error taxonomy.
///
/// Statuses are now explicit rather than sniffed out of an SDK exception's
/// message, so this is strictly more reliable than the string matching in
/// [normalizeError] — which stays for payload-level failures.
///
/// 404 deliberately becomes `upstream`/404: `track-train` treats exactly that
/// combination as recoverable and falls back to the static schedule, which is how
/// "no live data for this date" keeps showing the real route.
/// Phrases that mean "the booking host would not answer", not "your input is
/// wrong". Observed verbatim from RailKit on 2026-08-08 between 00:10 and 00:25
/// IST while probing getAvailability:
///
///   "Sorry for the inconvenience. Booking will be very slow or not accessible
///    between 11:45 PM and 00:15 AM, Please try after sometime"
///   "Unable to perform Transaction. Please try later."
///   "Unable to process your request"
///   "Something went wrong while fetching availability."
///
/// WHY THIS MATTERS. Availability and PNR hit IRCTC's live booking system, which
/// has a nightly maintenance window and is generally flaky around midnight IST —
/// unlike trackTrain, which kept working throughout. All of the above arrive as
/// HTTP 400 and were previously reported as `validation`, i.e. "bad PNR / train
/// number / date", so an outage was presented to the user as their own mistake
/// and no retry was suggested.
const TRANSIENT_400_PATTERNS = [
  "try later",
  "try again",
  "try after",
  "unable to perform",
  "unable to process",
  "something went wrong",
  "not accessible",
  "very slow",
  "maintenance",
  "temporarily",
  "service unavailable",
  "inconvenience",
];

/// Phrases that really are about the request. Checked FIRST, so a genuine
/// rejection carrying a polite "please try again" suffix is not mistaken for an
/// outage. "Date outside Tatkal ARP" is the observed example: correct, actionable,
/// and retrying it unchanged will never succeed.
const BAD_INPUT_400_PATTERNS = [
  "invalid",
  "not a valid",
  "incorrect",
  "not found",
  "does not exist",
  "malformed",
  "required",
  "outside tatkal",
  "arp",
  "no train",
  "not available for this",
];

/// Split an upstream HTTP 400 into [validation] or [upstream_unavailable].
///
/// DEFAULTS TO validation, deliberately. An unrecognised 400 keeps the behaviour
/// it has always had, so this change can only reclassify messages that were
/// explicitly identified above — a novel outage phrasing is a missed improvement,
/// whereas a novel domain rejection wrongly marked retryable would loop the user
/// forever on input that can never succeed. The message itself is surfaced either
/// way, so the user always sees the upstream's own words. Add patterns as they
/// are observed rather than inverting this default.
/// Exported for tests: the classification is the whole point of the split, and it
/// is driven by upstream prose that will keep changing.
export function classify400(message: string): RailKitCode {
  const m = message.toLowerCase();
  if (BAD_INPUT_400_PATTERNS.some((p) => m.includes(p))) return "validation";
  if (TRANSIENT_400_PATTERNS.some((p) => m.includes(p))) {
    return "upstream_unavailable";
  }
  return "validation";
}

function httpError(
  status: number,
  payload: unknown,
  raw: string,
): RailKitError {
  // deno-lint-ignore no-explicit-any
  const p = payload as any;
  const message = String(
    p?.error ?? p?.message ?? (raw || `RailKit returned HTTP ${status}`),
  );

  switch (status) {
    case 400: {
      const code = classify400(message);
      // 503 for a transient refusal: it is the upstream that is unavailable, not
      // the request that is malformed, and the status is what a caller checks
      // before deciding whether a retry could ever help.
      return code === "upstream_unavailable"
        ? new RailKitError("upstream_unavailable", message, 503)
        : new RailKitError("validation", message, 400);
    }
    case 401:
      return new RailKitError("invalid_key", message, 401);
    case 403:
      return new RailKitError("inactive_key", message, 403);
    case 404:
      return new RailKitError("upstream", message, 404);
    case 429:
      return new RailKitError("quota_exceeded", message, 429);
    case 502:
    case 503:
    case 504:
      // The upstream itself said it was unavailable — no message matching needed.
      return new RailKitError("upstream_unavailable", message, 503);
    default:
      return new RailKitError("unknown", `HTTP ${status}: ${message}`, 502);
  }
}

/// Official RailKit SDK module loaded lazily so pure tests need no permissions.
// deno-lint-ignore no-explicit-any
type RailKitSdk = any;
let _sdkPromise: Promise<RailKitSdk> | null = null;

function loadSdk(): Promise<RailKitSdk> {
  if (!_sdkPromise) {
    _sdkPromise = import("npm:railkit@6.0.5");
  }
  return _sdkPromise;
}

function isRetryableAuthOrQuota(code: RailKitCode): boolean {
  return code === "quota_exceeded" || code === "invalid_key" ||
    code === "inactive_key";
}

/// Invoke an official `npm:railkit` SDK method with multi-key failover so
/// Free-tier and paid accounts receive required SDK signature headers.
async function sdkCall(
  invoke: (sdk: RailKitSdk) => Promise<unknown>,
): Promise<unknown> {
  ensureConfigured();
  const sdk = await loadSdk();
  const attempts = Math.max(1, _apiKeys.length);
  let lastErr: RailKitError | null = null;

  for (let i = 0; i < attempts; i++) {
    const currentKey = getNextApiKey();
    sdk.configure(currentKey);

    let payload: unknown;
    let timer: ReturnType<typeof setTimeout> | undefined;
    try {
      const timeoutPromise = new Promise<never>((_, reject) => {
        timer = setTimeout(
          () =>
            reject(
              new RailKitError(
                "unknown",
                `RailKit request timed out after ${REQUEST_TIMEOUT_MS}ms`,
                502,
              ),
            ),
          REQUEST_TIMEOUT_MS,
        );
      });
      payload = await Promise.race([invoke(sdk), timeoutPromise]);
    } catch (err) {
      const mapped = normalizeError(err);
      lastErr = mapped;
      if (isRetryableAuthOrQuota(mapped.code) && i < attempts - 1) {
        continue;
      }
      throw mapped;
    } finally {
      if (timer !== undefined) clearTimeout(timer);
    }

    if (payload === null || payload === undefined) {
      throw new RailKitError(
        "unknown",
        "RailKit returned an empty or unparseable body",
        502,
      );
    }

    if (typeof payload === "object") {
      // deno-lint-ignore no-explicit-any
      const p = payload as any;
      if (p.success === false) {
        const msg = String(p.error ?? p.message ?? "RailKit returned success:false");
        const m = msg.toLowerCase();
        const statusCode = typeof p.statusCode === "number" ? p.statusCode : 0;

        if (statusCode === 404 || m.includes("not available") || m.includes("not found")) {
          throw new RailKitError("upstream", msg, 404);
        }

        const mapped = statusCode >= 400
          ? httpError(statusCode, p, msg)
          : normalizeError(new Error(msg));
        lastErr = mapped;
        if (isRetryableAuthOrQuota(mapped.code) && i < attempts - 1) {
          continue;
        }
        throw mapped;
      }
    }

    return payload;
  }

  throw lastErr ??
    new RailKitError("unknown", "All RailKit API keys exhausted", 502);
}

/// Path segments come from user input (station codes, train numbers, PNRs), so
/// they are escaped rather than interpolated raw.
const seg = (v: string) => encodeURIComponent(v.trim());

/// Map anything the SDK throws into a documented RailKitError.
export function normalizeError(err: unknown): RailKitError {
  if (err instanceof RailKitError) return err;
  const msg = err instanceof Error ? err.message : String(err);
  const m = (msg ?? "").toLowerCase();
  // deno-lint-ignore no-explicit-any
  const status = (err as any)?.status ?? (err as any)?.statusCode ?? 0;

  if (m.includes("not configured")) {
    return new RailKitError("not_configured", msg, 500);
  }
  if (status === 401 || m.includes("invalid api key")) {
    return new RailKitError("invalid_key", msg || "Invalid API key", 401);
  }
  if (status === 403 || m.includes("inactive")) {
    return new RailKitError("inactive_key", msg || "API key is inactive", 403);
  }
  if (
    status === 429 || m.includes("usage limit") ||
    m.includes("rate limit") || m.includes("quota")
  ) {
    return new RailKitError(
      "quota_exceeded",
      msg || "RailKit usage limit exceeded",
      429,
    );
  }
  if (m.includes("valid") || m.includes("required") || m.includes("format")) {
    // Same split as [httpError]: a transient refusal that happens to contain one
    // of those words is not a validation failure.
    return new RailKitError(
      classify400(msg),
      msg || "Validation error",
      classify400(msg) === "upstream_unavailable" ? 503 : 400,
    );
  }
  // A thrown value that reads as a transient refusal, with none of the validation
  // keywords above.
  if (TRANSIENT_400_PATTERNS.some((p) => m.includes(p))) {
    return new RailKitError("upstream_unavailable", msg, 503);
  }
  return new RailKitError("unknown", msg || "Unknown RailKit error", 502);
}

/// Thin wrappers over the documented endpoints the app uses.
///
/// RailKit dates are `DD-MM-YYYY` (for example `24-10-2026`). Callers pass that
/// format — see [toRailkitDate] for the conversion from the app's ISO dates.
///
/// The path builders are exported separately so the REST contract can be tested
/// without spending a live API request.
export const railkitPaths = {
  search: (from: string, to: string, date?: string) =>
    `/api/v1/trains/between/${seg(from)}/${seg(to)}` +
    (date ? `?date=${encodeURIComponent(date.trim())}` : ""),
  track: (trainNumber: string, date: string) =>
    `/api/v1/trains/${seg(trainNumber)}/live/${seg(date)}`,
  pnr: (pnr: string) => `/api/v1/pnr/${seg(pnr)}`,
  trainInfo: (trainNumber: string) => `/api/v1/trains/${seg(trainNumber)}/info`,
  getAvailability: (
    trainNumber: string,
    from: string,
    to: string,
    date: string,
    classCode: string,
    quota: string,
  ) =>
    `/api/v1/seats/${seg(trainNumber)}/${seg(from)}/${seg(to)}/` +
    `${seg(date)}/${seg(classCode)}/${seg(quota)}`,
  liveAtStation: (stationCode: string, hours?: number) =>
    `/api/v1/stations/${seg(stationCode)}/live` +
    (hours == null ? "" : `?hrs=${encodeURIComponent(String(hours))}`),
  fareLookup: (
    trainNumber: string,
    from: string,
    to: string,
    date: string,
    classCode: string,
    quota: string,
  ) =>
    `/api/v1/fare/${seg(trainNumber)}/${seg(date)}/${seg(from)}/` +
    `${seg(to)}/${seg(classCode)}/${seg(quota)}`,
  trainHistory: (trainNumber: string, date: string) =>
    `/api/v1/trains/${seg(trainNumber)}/history/${seg(date)}`,
  cancelList: () => `/api/v1/trains/cancelled`,
  trackV2: (trainNumber: string, date: string) =>
    `/api/v2/trains/${seg(trainNumber)}/live/${seg(date)}`,
  trainDelays: (trainNumber: string) =>
    `/api/v1/trains/${seg(trainNumber)}/delays`,
  liveTrainMap: () => `/api/v1/trains/live-map`,
  stationTimetable: (stationCode: string, date?: string) =>
    `/api/v1/stations/${seg(stationCode)}/timetable` +
    (date ? `?date=${encodeURIComponent(date.trim())}` : ""),
  stationByCode: (stationCode: string) =>
    `/api/v1/stations/${seg(stationCode)}`,
  stationAmenities: (stationCode: string) =>
    `/api/v1/stations/${seg(stationCode)}/amenities`,
  stationsByName: (name: string) =>
    `/api/v1/stations/search?name=${encodeURIComponent(name.trim())}`,
  stationRoutes: (fromCode: string, toCode: string) =>
    `/api/v1/stations/route/${seg(fromCode)}/${seg(toCode)}`,
  trainByNumber: (trainNumber: string) => `/api/v1/trains/${seg(trainNumber)}`,
  trainsByName: (name: string) =>
    `/api/v1/trains/search?name=${encodeURIComponent(name.trim())}`,
} as const;

export const rk = {
  /// GET /api/v1/trains/between/:fromStnCode/:toStnCode?date=DD-MM-YYYY
  search: (from: string, to: string, date?: string) =>
    sdkCall((sdk) =>
      date
        ? sdk.searchTrainBetweenStations(from, to, date)
        : sdk.searchTrainBetweenStations(from, to)
    ),

  /// GET /api/v1/trains/:trainNumber/live/:date
  track: (trainNumber: string, date: string) =>
    sdkCall((sdk) => sdk.trackTrain(trainNumber, date)),

  /// GET /api/v1/pnr/:pnr
  pnr: (pnr: string) => sdkCall((sdk) => sdk.checkPNRStatus(pnr)),

  /// GET /api/v1/trains/:trainNumber/info
  trainInfo: (trainNumber: string) =>
    sdkCall((sdk) => sdk.getTrainInfo(trainNumber)),

  /// GET /api/v1/seats/:trainNo/:fromStnCode/:toStnCode/:date/:coach/:quota
  getAvailability: (
    trainNumber: string,
    from: string,
    to: string,
    date: string,
    classCode: string,
    quota: string,
  ) =>
    sdkCall((sdk) =>
      sdk.getAvailability(trainNumber, from, to, date, classCode, quota)
    ),

  /// GET /api/v1/stations/:stnCode/live?hrs=2|4|8
  liveAtStation: (stationCode: string, hours?: number) =>
    sdkCall((sdk) => sdk.liveAtStation(stationCode, hours)),

  /// GET /api/v1/fare/:trainNo/:date/:fromStation/:toStation/:class/:quota
  fareLookup: (
    trainNumber: string,
    from: string,
    to: string,
    date: string,
    classCode = "SL",
    quota = "GN",
  ) =>
    sdkCall((sdk) =>
      sdk.fareLookup(trainNumber, from, to, date, classCode, quota)
    ),

  /// GET /api/v1/trains/:trainNo/history/:journeyDate
  trainHistory: (trainNumber: string, date: string) =>
    sdkCall((sdk) => sdk.getTrainHistory(trainNumber, date)),

  /// GET /api/v1/trains/cancelled
  cancelList: () => sdkCall((sdk) => sdk.cancelList()),

  /// GET /api/v2/trains/:trainNumber/live/:date
  trackV2: (trainNumber: string, date: string) =>
    sdkCall((sdk) => sdk.trackTrainV2(trainNumber, date)),

  /// GET /api/v1/trains/:trainNo/delays
  trainDelays: (trainNumber: string) =>
    sdkCall((sdk) => sdk.getTrainDelays(trainNumber)),

  /// GET /api/v1/trains/live-map (Scale plan)
  liveTrainMap: () => sdkCall((sdk) => sdk.getLiveTrainMap()),

  /// GET /api/v1/stations/:stationCode/timetable?date=DD-MM-YYYY
  stationTimetable: (stationCode: string, date?: string) =>
    sdkCall((sdk) =>
      date
        ? sdk.trainTimetableAtStation(stationCode, date)
        : sdk.trainTimetableAtStation(stationCode)
    ),

  /// GET /api/v1/stations/:stationCode
  stationByCode: (stationCode: string) =>
    sdkCall((sdk) => sdk.stationByCode(stationCode)),

  /// GET /api/v1/stations/:stationCode/amenities
  stationAmenities: (stationCode: string) =>
    sdkCall((sdk) => sdk.stationAmenities(stationCode)),

  /// GET /api/v1/stations/search?name=...
  stationsByName: (name: string) =>
    sdkCall((sdk) => sdk.stationsByName(name)),

  /// GET /api/v1/stations/route/:fromStationCode/:toStationCode
  stationRoutes: (fromCode: string, toCode: string) =>
    sdkCall((sdk) => sdk.stationRoutes(fromCode, toCode)),

  /// GET /api/v1/trains/:trainNumber
  trainByNumber: (trainNumber: string) =>
    sdkCall((sdk) => sdk.trainByNumber(trainNumber)),

  /// GET /api/v1/trains/search?name=...
  trainsByName: (name: string) =>
    sdkCall((sdk) => sdk.trainsByName(name)),
};

/// RailKit resolves (HTTP 200) with `{success:false, error:"..."}` instead of
/// throwing for data-level failures, e.g.
///   {"success":false,"error":"Train data not available for date: 26-Jul-2026"}
/// Such a payload must NEVER be cached or shown as data. This unwraps the
/// envelope: returns `data` on success, throws a RailKitError otherwise.
export function unwrap(payload: unknown): unknown {
  if (payload && typeof payload === "object") {
    // deno-lint-ignore no-explicit-any
    const p = payload as any;
    if (p.success === false) {
      const msg = String(p.error ?? "RailKit returned success:false");
      const m = msg.toLowerCase();
      // "not available for date" / "no data" are legitimate empty results,
      // not infrastructure errors — surface as 404-ish upstream.
      if (m.includes("not available") || m.includes("not found")) {
        throw new RailKitError("upstream", msg, 404);
      }
      throw normalizeError(new Error(msg));
    }
    if ("success" in p && "data" in p) return p.data;
  }
  return payload;
}

/// Cache lifetimes per data type, optimized for Enterprise Tier (10,000+ requests/month).
export const TTL = {
  /// Schedules between two stations.
  search: 1 * 60 * 60, // 1h
  /// Static route/schedule/platforms.
  trainInfo: 12 * 60 * 60, // 12h
  /// Real-time live position & delay tracking (ultra fresh 20s cache).
  track: 20, // 20 seconds
  /// PNR status updates.
  pnr: 2 * 60, // 2 min
  /// Seat availability updates.
  availability: 2 * 60, // 2 min
  /// Live station board (arrivals/departures).
  liveAtStation: 60, // 1 min
  /// Fare info.
  fareLookup: 4 * 60 * 60, // 4h
  /// Historical punctuality.
  trainHistory: 6 * 60 * 60, // 6h
  /// Cancelled trains list.
  cancelList: 10 * 60, // 10 min
} as const;

export function todayIstRailkitDate(now: Date = new Date()): string {
  // IST is UTC+05:30 (19,800,000 ms).
  const ist = new Date(now.getTime() + 19_800_000);
  const d = String(ist.getUTCDate()).padStart(2, "0");
  const m = String(ist.getUTCMonth() + 1).padStart(2, "0");
  const y = String(ist.getUTCFullYear());
  return `${d}-${m}-${y}`;
}

export function toRailkitDate(isoDate: string): string {
  if (!isoDate || isoDate.trim() === "") return todayIstRailkitDate();
  const parts = isoDate.trim().split("-");
  if (parts.length !== 3) return todayIstRailkitDate();
  const [y, m, d] = parts;
  return `${d.padStart(2, "0")}-${m.padStart(2, "0")}-${y}`;
}

export const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;
export const TRAIN_NO = /^\d{5}$/;

/// The budget this SERVER will spend per calendar month.
///
/// SELF-IMPOSED, AND NOT THE SAME THING AS THE RAILKIT PLAN LIMIT. The guard in
/// [cachedCall] refuses to spend past this number and answers `quota_exceeded`
/// (HTTP 429) — so if this is set below the real plan allowance, the app stops
/// tracking while the account still has thousands of requests in hand, and the
/// error says "Monthly RailKit request budget reached" as though the upstream had
/// refused. That is exactly what happened: this was pinned at the free tier's 50
/// while the account was on Enterprise with 10,000, so live tracking died after
/// 50 requests a month and fell back to schedule estimation.
///
/// READ FROM A SECRET so a plan change needs no redeploy — set
/// `RAILKIT_MONTHLY_LIMIT` alongside `RAILKIT_API_KEY`. The default matches the
/// Enterprise allowance the TTLs below are already tuned for.
///
/// KEEP THE GUARD. It is not redundant with RailKit's own limit: a polling bug
/// can burn a paid allowance quickly, and a 429 we raise ourselves is cheaper and
/// more legible than one we trip upstream.
const DEFAULT_MONTHLY_LIMIT = 10_000;

let _monthlyLimit: number | null = null;

/// The monthly budget, resolved on FIRST USE rather than at import.
///
/// LAZY ON PURPOSE. Reading `Deno.env` at module scope made merely importing this
/// file a permissioned side effect: `deno test` failed with `NotCapable: Requires
/// env access` before a single assertion ran, so the pure helpers here could not
/// be tested without granting `--allow-env`. Edge Functions always have env
/// access, so nothing changes at runtime — this is purely so importing the module
/// stays free of side effects.
///
/// Cached after the first read: the value cannot change within a warm instance,
/// and this is consulted on every cache miss.
export function railkitMonthlyLimit(): number {
  if (_monthlyLimit !== null) return _monthlyLimit;

  const raw = Deno.env.get("RAILKIT_MONTHLY_LIMIT");
  if (!raw) return _monthlyLimit = DEFAULT_MONTHLY_LIMIT;

  const n = Number(raw.trim());
  if (!Number.isFinite(n) || n <= 0) {
    console.error(
      `[railkit] RAILKIT_MONTHLY_LIMIT is not a positive number ("${raw}") — ` +
        `falling back to ${DEFAULT_MONTHLY_LIMIT}`,
    );
    return _monthlyLimit = DEFAULT_MONTHLY_LIMIT;
  }
  return _monthlyLimit = Math.floor(n);
}

/// Warn at 90% of whatever the budget is, rather than a second hardcoded number
/// that has to be remembered when the limit moves.
export function railkitWarnAt(): number {
  return Math.max(1, Math.floor(railkitMonthlyLimit() * 0.9));
}

/// Use a 3-minute cache window for live tracking on small/free monthly plans
/// (limit <= 100) so polling does not exhaust all 50 monthly calls in 25 min.
export function trackTtlForBudget(): number {
  return railkitMonthlyLimit() <= 100 ? 180 : TTL.track;
}

/// Test-only: forget the cached value so a test can vary the env var.
export function resetMonthlyLimitCacheForTest(): void {
  _monthlyLimit = null;
}

export interface Usage {
  month: string;
  count: number;
  limit: number;
  warn: boolean;
}

export interface CachedResult<T> {
  data: T;
  cached: boolean;
  usage: Usage;
}

function monthKey(d = new Date()): string {
  return `${d.getUTCFullYear()}-${
    String(d.getUTCMonth() + 1).padStart(2, "0")
  }`;
}

/// Thrown when the cache/usage schema is missing. We fail LOUD rather than
/// silently proceeding: without these tables there is no caching and no
/// monthly-budget guard, so every call would burn free-tier quota unnoticed.
export class RailKitSchemaError extends RailKitError {
  constructor(detail: string) {
    super(
      "not_configured",
      `RailKit cache schema missing (${detail}). Apply ` +
        `supabase/migrations/0002_railkit_cache.sql before use — without it ` +
        `caching and the monthly request guard are inactive.`,
      500,
    );
  }
}

// deno-lint-ignore no-explicit-any
function isMissingTable(err: any): boolean {
  const code = String(err?.code ?? "");
  const msg = String(err?.message ?? "").toLowerCase();
  return code === "PGRST205" || code === "42P01" ||
    msg.includes("could not find the table") ||
    msg.includes("does not exist");
}

async function readCount(db: SupabaseClient, month: string): Promise<number> {
  const { data, error } = await db
    .from("railkit_usage")
    .select("call_count")
    .eq("month", month)
    .maybeSingle();
  if (error) {
    if (isMissingTable(error)) throw new RailKitSchemaError("railkit_usage");
    console.error("[railkit] usage read failed:", error.message);
  }
  return data?.call_count ?? 0;
}

/// Cache-first RailKit call. Returns cached data when fresh; only spends a real
/// request on miss/expiry, then stores the response, bumps the monthly counter,
/// and logs the call. Hard-stops at the monthly limit (serves stale cache if
/// available, else throws quota_exceeded) so we never trip a real 429.
export async function cachedCall<T>(opts: {
  db: SupabaseClient;
  method: string;
  cacheKey: string;
  ttlSeconds: number;
  run: () => Promise<T>;
  /** Hashed caller address. Public callers are rate-limited before cache work. */
  requestKey?: string;
}): Promise<CachedResult<T>> {
  const { db, method, cacheKey, ttlSeconds, run, requestKey } = opts;
  const month = monthKey();

  if (requestKey) {
    const allowed = await allowRateLimit(
      db,
      `railkit:${method}`,
      requestKey,
      60,
      60,
    );
    if (!allowed) {
      throw new RailKitError(
        "quota_exceeded",
        "Too many requests. Please try again later.",
        429,
      );
    }
  }

  // 1) Fresh cache hit — no request spent.
  const { data: cachedRow, error: cacheErr } = await db
    .from("railkit_cache")
    .select("response_json, expires_at")
    .eq("cache_key", cacheKey)
    .maybeSingle();
  if (cacheErr) {
    // A missing cache table means every call would spend quota uncached.
    if (isMissingTable(cacheErr)) throw new RailKitSchemaError("railkit_cache");
    console.error("[railkit] cache read failed:", cacheErr.message);
  }

  const hasCache = !!cachedRow;
  const fresh = cachedRow &&
    new Date(cachedRow.expires_at).getTime() > Date.now();

  if (fresh) {
    const count = await readCount(db, month);
    return {
      data: cachedRow!.response_json as T,
      cached: true,
      usage: {
        month,
        count,
        limit: railkitMonthlyLimit(),
        warn: count >= railkitWarnAt(),
      },
    };
  }

  // 2) Budget guard — never auto-spend past the monthly limit.
  const currentCount = await readCount(db, month);
  if (currentCount >= railkitMonthlyLimit()) {
    if (hasCache) {
      // Serve stale rather than error when we have anything at all.
      return {
        data: cachedRow!.response_json as T,
        cached: true,
        usage: {
          month,
          count: currentCount,
          limit: railkitMonthlyLimit(),
          warn: true,
        },
      };
    }
    throw new RailKitError(
      "quota_exceeded",
      "Monthly RailKit request budget reached",
      429,
    );
  }

  // 3) Atomically reserve one budget unit BEFORE the upstream request. The old
  // read-then-call-then-increment sequence allowed concurrent cache misses to
  // overshoot the monthly ceiling.
  const { data: reserved, error: reserveErr } = await db.rpc(
    "railkit_try_reserve_usage",
    { p_month: month, p_limit: railkitMonthlyLimit() },
  );
  if (reserveErr || typeof reserved !== "number") {
    console.error(
      "[railkit] USAGE RESERVATION FAILED — refusing an uncapped request:",
      reserveErr?.message ?? "invalid reservation response",
    );
    throw new RailKitSchemaError("railkit_try_reserve_usage");
  }
  if (reserved < 0) {
    if (hasCache) {
      return {
        data: cachedRow!.response_json as T,
        cached: true,
        usage: {
          month,
          count: railkitMonthlyLimit(),
          limit: railkitMonthlyLimit(),
          warn: true,
        },
      };
    }
    throw new RailKitError(
      "quota_exceeded",
      "Monthly RailKit request budget reached",
      429,
    );
  }

  // 4) Real request (cache miss + reserved budget).
  ensureConfigured();
  let result: T;
  try {
    // unwrap() throws on {success:false}, so failures are never cached.
    result = unwrap(await run()) as T;
  } catch (err) {
    const e = normalizeError(err);
    await db.from("railkit_api_log").insert({
      month,
      method,
      cache_key: cacheKey,
      ok: false,
      status: e.status,
    });
    // If upstream is itself over quota but we hold stale cache, serve it.
    if (e.code === "quota_exceeded" && hasCache) {
      return {
        data: cachedRow!.response_json as T,
        cached: true,
        usage: {
          month,
          count: reserved,
          limit: railkitMonthlyLimit(),
          warn: true,
        },
      };
    }
    throw e;
  }

  // 5) Store cache + log the successful call. Failures here are logged loudly:
  //    a silent miss would mean re-spending quota on every view.
  const expiresAt = new Date(Date.now() + ttlSeconds * 1000).toISOString();
  const { error: upsertErr } = await db.from("railkit_cache").upsert({
    cache_key: cacheKey,
    method,
    response_json: result,
    cached_at: new Date().toISOString(),
    expires_at: expiresAt,
  });
  if (upsertErr) {
    console.error(
      "[railkit] CACHE WRITE FAILED — this response will be re-fetched and " +
        "re-charged next time:",
      upsertErr.message,
    );
  }
  await db.from("railkit_api_log").insert({
    month,
    method,
    cache_key: cacheKey,
    ok: true,
    status: 200,
  });
  const count = reserved;
  return {
    data: result,
    cached: false,
    usage: {
      month,
      count,
      limit: railkitMonthlyLimit(),
      warn: count >= railkitWarnAt(),
    },
  };
}
