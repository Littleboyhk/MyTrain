// The two pure decisions behind the train-name cache: what may be WRITTEN to it,
// and what may be ASKED of it.
//
// WHY THEY LIVE HERE RATHER THAN AT THEIR CALL SITES. Both were inline — one in
// `_shared/railradar.ts`, one in `train-names/index.ts` — and neither could be
// tested there: the first needs a database handle to reach, and importing the
// second starts an HTTP server, because `index.ts` calls `Deno.serve` at module
// scope. Pulled out, they are ordinary functions with a test file beside them
// (`train_names.test.ts`), which is the same arrangement as `railkit_errors.ts`.
//
// THE VALIDITY BAR IS DELIBERATELY THE SAME IN BOTH DIRECTIONS, and the same as
// the migration's backfill and the client's `isValidIRTrainNumber`: 4–5 digits.
// Four definitions of "a train number" that can drift apart is how a row gets
// written that the read path then refuses to serve.

/// Hard ceiling on one `train-names` request. A search result is ~15 rows; 60
/// leaves room for a long list without letting a caller ask for the whole table
/// in one go. Mirrored by `RemoteTrainNames.maxPerRequest` on the client.
export const MAX_TRAIN_NUMBERS = 60;

/// An Indian Railways train number: 4 or 5 digits, nothing else.
const TRAIN_NUMBER = /^\d{4,5}$/;

/// The requested numbers, normalised, validated, de-duplicated and capped.
///
/// INVALID ENTRIES ARE DROPPED, NOT REJECTED. One malformed number in a list of
/// fifteen should not cost the other fourteen their names, so this filters rather
/// than throwing; the caller decides only whether the *request* was shaped like an
/// array at all.
export function normalizeTrainNumbers(
  raw: readonly unknown[],
  max: number = MAX_TRAIN_NUMBERS,
): string[] {
  const seen = new Set<string>();
  for (const entry of raw) {
    // Checked BEFORE adding, so the cap is a true upper bound.
    if (seen.size >= max) break;
    const n = String(entry ?? "").trim();
    if (!TRAIN_NUMBER.test(n)) continue;
    seen.add(n);
  }
  return [...seen];
}

/// The train number and name carried by a RailRadar `route_detail` payload, or
/// null when there is nothing usable to store.
///
/// Shape: `{ train: { number, name, ... }, route: [...] }`. Everything else
/// returns null — a different method's payload, a partial body, or a
/// `{success:false}` envelope — because the write-back runs for every cached
/// method and only route detail carries a name.
export function trainNameFromPayload(
  payload: unknown,
): { number: string; name: string } | null {
  if (!payload || typeof payload !== "object") return null;
  // deno-lint-ignore no-explicit-any
  const train = (payload as any).train;
  if (!train || typeof train !== "object") return null;

  const number = String(train.number ?? "").trim();
  const name = String(train.name ?? "").trim();
  if (!TRAIN_NUMBER.test(number) || name === "") return null;
  return { number, name };
}
