import { corsHeaders, json } from "../_shared/cors.ts";
import { admin } from "../_shared/supabaseAdmin.ts";
import { normalizeTrainNumbers } from "../_shared/train_names.ts";
import { allowRateLimit, requestFingerprint } from "../_shared/security.ts";

// POST { train_numbers: ["16525", "12951"] } -> { names: { "16525": "..." } }
//
// WHAT THIS IS FOR. A search result shows fifteen trains at once, and every
// provider names them with Indian Railways' 16-character field — `CAPE SBC
// EXPRESS`, `QLN UBL SPL`. RailRadar has the readable current name but costs one
// request per train against a 50/DAY budget, so it cannot name a list. This serves
// names already learned (see `_shared/railradar.ts`), in ONE request for the whole
// list.
//
// IT CANNOT SPEND QUOTA. There is no RailRadar call on this path at all — it is a
// single indexed table read. A number this table has never seen is simply absent
// from the response, and the client keeps whatever name it already had. That is
// also why it is safe to call on every search.
//
// EXPIRED ROWS ARE MISSES. `train_names` has a bounded 90-day TTL (see migration
// 0009), and the filter below means a row past its expiry is treated as unknown
// rather than served. The scheduled cleanup deletes them, but the read path does
// not depend on the cleanup having run.

/// Hard ceiling on one request, and the reasoning behind the number, live in
/// `_shared/train_names.ts` as `MAX_TRAIN_NUMBERS`, beside the normalisation that
/// enforces it.

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // deno-lint-ignore no-explicit-any
    const body: any = await req.json().catch(() => ({}));
    const raw = body.train_numbers;

    if (!Array.isArray(raw)) {
      return json(
        { error: "train_numbers must be an array", code: "validation" },
        400,
      );
    }

    // Normalise, validate and de-duplicate. Invalid entries are DROPPED rather
    // than failing the request: one malformed number in a list of fifteen should
    // not cost the other fourteen their names. Unit-tested in
    // `_shared/train_names.test.ts`.
    const numbers = normalizeTrainNumbers(raw);

    if (numbers.length === 0) {
      return json({ names: {}, count: 0 });
    }

    const db = admin();
    if (!await allowRateLimit(
      db,
      "train-names",
      await requestFingerprint(req),
      60,
      60,
    )) {
      return json({ error: "too many requests" }, 429);
    }

    const { data, error } = await db
      .from("train_names")
      .select("train_number, name, source")
      .in("train_number", numbers)
      .gt("expires_at", new Date().toISOString());

    if (error) {
      // A missing table means migration 0009 has not been applied. That is a
      // deployment state, not a client error, and it must not break search — the
      // client treats an error the same as "no names known".
      const msg = String(error.message ?? "").toLowerCase();
      const missing = error.code === "PGRST205" || error.code === "42P01" ||
        msg.includes("could not find the table") || msg.includes("does not exist");
      if (missing) {
        console.warn(
          "[train-names] train_names table missing — apply " +
            "supabase/migrations/0009_train_names.sql",
        );
        return json({ names: {}, count: 0, schema: "missing" });
      }
      console.error("[train-names] read failed:", error.message);
      return json({ error: error.message, code: "unknown" }, 502);
    }

    const names: Record<string, string> = {};
    const sources: Record<string, string> = {};
    for (const row of data ?? []) {
      const number = String(row.train_number ?? "").trim();
      const name = String(row.name ?? "").trim();
      if (number === "" || name === "") continue;
      names[number] = name;
      sources[number] = String(row.source ?? "railradar");
    }

    return json({
      names,
      sources,
      count: Object.keys(names).length,
      asked: numbers.length,
    });
  } catch (err) {
    console.error("[train-names] unexpected:", String(err));
    return json({ error: String(err), code: "unknown" }, 500);
  }
});
