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
    const res = await cachedCall({
      db: admin(),
      method: "cancel_list",
      cacheKey: "cancel_list",
      ttlSeconds: TTL.cancelList,
      requestKey: await requestFingerprint(req),
      run: () => rk.cancelList(),
    });
    return json(res);
  } catch (err) {
    const e = err instanceof RailKitError ? err : normalizeError(err);
    return json({ error: e.message, code: e.code }, e.status);
  }
});
