import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

/** Public-input validation shared by write and tracking functions. */
export const TRAIN_NUMBER = /^\d{3,6}$/;
export const ANON_ID = /^[a-f0-9]{32}$/i;

export function isIsoDate(value: unknown): value is string {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false;
  }
  const [year, month, day] = value.split("-").map(Number);
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCFullYear() === year &&
    date.getUTCMonth() === month - 1 &&
    date.getUTCDate() === day;
}

/**
 * Supabase's gateway supplies the client address. Hash it before persisting it
 * in the rate-limit table so the limiter does not become an IP log.
 */
export async function requestFingerprint(req: Request): Promise<string> {
  const realIp = req.headers.get("x-real-ip")?.trim();
  const forwarded = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  const address = realIp || forwarded || "unknown";
  const salt = Deno.env.get("POSITION_HASH_SALT") ?? "rate-limit";
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`${salt}:${address}`),
  );
  return [...new Uint8Array(digest)]
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

/** Atomic, server-side request budget. Fails closed if the schema is missing. */
export async function allowRateLimit(
  db: SupabaseClient,
  bucket: string,
  subject: string,
  limit: number,
  windowSeconds: number,
): Promise<boolean> {
  const { data, error } = await db.rpc("consume_api_rate_limit", {
    p_bucket: bucket,
    p_subject: subject,
    p_limit: limit,
    p_window_seconds: windowSeconds,
  });
  if (error) {
    console.error("[security] rate-limit check failed:", error.message);
    return false;
  }
  return data === true;
}

/** Internal cron functions accept only the Supabase service-role bearer. */
export function isInternalRequest(req: Request): boolean {
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!serviceKey) return false;
  return req.headers.get("Authorization") === `Bearer ${serviceKey}`;
}

export function validAnonId(value: unknown): value is string {
  return typeof value === "string" && ANON_ID.test(value);
}
