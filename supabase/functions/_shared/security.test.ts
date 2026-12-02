import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { isIsoDate, validAnonId } from "./security.ts";

Deno.test("date validation rejects impossible calendar dates", () => {
  assertEquals(isIsoDate("2026-02-28"), true);
  assertEquals(isIsoDate("2026-02-29"), false);
  assertEquals(isIsoDate("2026-13-01"), false);
  assertEquals(isIsoDate("2026-1-1"), false);
});

Deno.test("anonymous contributor ids must be 16 random bytes in hex", () => {
  assertEquals(validAnonId("0123456789abcdef0123456789abcdef"), true);
  assertEquals(validAnonId("short"), false);
  assertEquals(validAnonId("0123456789abcdef0123456789abcdeg"), false);
});
