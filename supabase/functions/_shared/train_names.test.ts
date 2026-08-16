// The server-side rules of the train-name cache, tested without a database.
//
// WHAT IS AT STAKE IN EACH DIRECTION.
//
//  * `trainNameFromPayload` decides what gets WRITTEN. The write-back runs for
//    every cached RailRadar method, and RailRadar answers HTTP 200 with
//    `{success:false, error:{...}}` for data-level failures — so a careless bar
//    here caches an error body as a train's name and then serves it to everyone.
//  * `normalizeTrainNumbers` decides what gets ASKED. It is called on every
//    search, with numbers that came from a provider's payload, so it is the one
//    place a malformed list must be made harmless rather than fatal.
//
// Neither needs a network, a database or a server, which is the reason they were
// lifted out of the two files that do.

import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  MAX_TRAIN_NUMBERS,
  normalizeTrainNumbers,
  trainNameFromPayload,
} from "./train_names.ts";

/// A real RailRadar route_detail body, trimmed to the fields that matter here.
const routeDetail = {
  train: {
    number: "16525",
    name: "KSR Bengaluru Express",
    type: "Express",
  },
  route: [{ sequence: 1, isHalt: true }],
};

Deno.test("a route payload yields the number and name to store", () => {
  assertEquals(trainNameFromPayload(routeDetail), {
    number: "16525",
    name: "KSR Bengaluru Express",
  });
});

Deno.test("surrounding whitespace is trimmed off both fields", () => {
  assertEquals(
    trainNameFromPayload({ train: { number: " 12951 ", name: " Rajdhani  " } }),
    { number: "12951", name: "Rajdhani" },
  );
});

Deno.test("nothing is stored for a payload that is not route detail", async (t) => {
  // The write-back is called for EVERY cached method, so most calls land here.
  const rejected: Record<string, unknown> = {
    "a null body": null,
    "a string body": "16525",
    "a number body": 16525,
    "an array body": [{ train: { number: "16525", name: "X" } }],
    "no train key at all": { route: [] },
    "a null train": { train: null },
    "a train that is a string": { train: "16525" },
    "a RailRadar error envelope": {
      success: false,
      error: { code: "NOT_FOUND", message: "Train not found" },
    },
  };

  for (const [label, payload] of Object.entries(rejected)) {
    await t.step(label, () => {
      assertEquals(trainNameFromPayload(payload), null);
    });
  }
});

Deno.test("a train number that is not 4-5 digits is not stored", async (t) => {
  // The same bar as the migration's backfill and the client's
  // isValidIRTrainNumber. A row this rejects could never be served anyway,
  // because the read path validates identically.
  const rejected = ["", "   ", "123", "123456", "16A25", "1652.5", "-1652"];

  for (const number of rejected) {
    await t.step(JSON.stringify(number), () => {
      assertEquals(
        trainNameFromPayload({ train: { number, name: "Some Express" } }),
        null,
      );
    });
  }
});

Deno.test("a missing or blank name is not stored", async (t) => {
  const rejected: unknown[] = [undefined, null, "", "   "];

  for (const name of rejected) {
    await t.step(JSON.stringify(name) ?? "undefined", () => {
      assertEquals(
        trainNameFromPayload({ train: { number: "16525", name } }),
        null,
      );
    });
  }
});

Deno.test("a numeric name is stringified rather than dropped", () => {
  // Defensive: not seen in a payload, but a name that arrives as a number should
  // be stored as its text, not silently discarded.
  assertEquals(trainNameFromPayload({ train: { number: "16525", name: 42 } }), {
    number: "16525",
    name: "42",
  });
});

Deno.test("requested numbers are trimmed, validated and de-duplicated", () => {
  assertEquals(
    normalizeTrainNumbers([" 16525 ", "16525", "12951", 12626, "0000"]),
    ["16525", "12951", "12626", "0000"],
  );
});

Deno.test("one bad entry does not cost the others their names", () => {
  // The reason invalid entries are dropped instead of rejected: a fifteen-row
  // result list should not go unnamed because one row had a junk number.
  assertEquals(
    normalizeTrainNumbers(["16525", "ABCDE", null, undefined, {}, [], "12951"]),
    ["16525", "12951"],
  );
});

Deno.test("an empty or all-invalid list normalises to nothing", () => {
  assertEquals(normalizeTrainNumbers([]), []);
  assertEquals(normalizeTrainNumbers(["", "   ", "1", "abc"]), []);
});

Deno.test("the batch is capped, and the cap is an upper bound", () => {
  const many = Array.from({ length: 200 }, (_, i) => String(10000 + i));

  assertEquals(normalizeTrainNumbers(many).length, MAX_TRAIN_NUMBERS);
  assertEquals(normalizeTrainNumbers(many, 3), ["10000", "10001", "10002"]);
  assertEquals(normalizeTrainNumbers(many, 0), []);
});

Deno.test("the cap counts distinct numbers, not entries", () => {
  // A list of the same number repeated is one lookup, not a spent budget.
  const repeated = Array.from({ length: 100 }, () => "16525");
  assertEquals(normalizeTrainNumbers(repeated, 2), ["16525"]);
});

Deno.test("the cap matches the client's batch size", () => {
  // `RemoteTrainNames.maxPerRequest` is asserted to be this same 60 in
  // test/remote_train_names_test.dart. Both sides pin it, so a silent divergence
  // — which would quietly drop names from a long list — fails a test somewhere.
  assertEquals(MAX_TRAIN_NUMBERS, 60);
});
