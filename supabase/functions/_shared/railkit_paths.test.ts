import {
  assertEquals,
  assertMatch,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  RAILKIT_BASE_URL,
  railkitPaths,
  toRailkitDate,
  TRAIN_NO,
} from "./railkit.ts";

Deno.test("RailKit REST transport uses the current API host", () => {
  assertEquals(RAILKIT_BASE_URL, "https://api.railkit.in");
});

Deno.test("RailKit dates convert from the app ISO format", () => {
  assertEquals(toRailkitDate("2026-10-24"), "24-10-2026");
  assertMatch(toRailkitDate(""), /^\d{2}-\d{2}-\d{4}$/);
});

Deno.test("RailKit endpoints use the documented v1 routes", () => {
  assertEquals(
    railkitPaths.search("NDLS", "BCT", "24-10-2026"),
    "/api/v1/trains/between/NDLS/BCT?date=24-10-2026",
  );
  assertEquals(
    railkitPaths.track("12345", "24-10-2026"),
    "/api/v1/trains/12345/live/24-10-2026",
  );
  assertEquals(
    railkitPaths.pnr("6948325823"),
    "/api/v1/pnr/6948325823",
  );
  assertEquals(
    railkitPaths.trainInfo("12345"),
    "/api/v1/trains/12345/info",
  );
  assertEquals(
    railkitPaths.getAvailability(
      "12904",
      "NZM",
      "BDTS",
      "31-10-2026",
      "3A",
      "GN",
    ),
    "/api/v1/seats/12904/NZM/BDTS/31-10-2026/3A/GN",
  );
  assertEquals(
    railkitPaths.liveAtStation("NDLS", 2),
    "/api/v1/stations/NDLS/live?hrs=2",
  );
  assertEquals(
    railkitPaths.fareLookup(
      "12904",
      "NZM",
      "BDTS",
      "31-10-2026",
      "3A",
      "GN",
    ),
    "/api/v1/fare/12904/31-10-2026/NZM/BDTS/3A/GN",
  );
  assertEquals(
    railkitPaths.trainHistory("12301", "23-10-2026"),
    "/api/v1/trains/12301/history/23-10-2026",
  );
  assertEquals(railkitPaths.cancelList(), "/api/v1/trains/cancelled");
  assertEquals(
    railkitPaths.trackV2("20888", "02-12-2026"),
    "/api/v2/trains/20888/live/02-12-2026",
  );
  assertEquals(
    railkitPaths.trainDelays("12342"),
    "/api/v1/trains/12342/delays",
  );
  assertEquals(railkitPaths.liveTrainMap(), "/api/v1/trains/live-map");
  assertEquals(
    railkitPaths.stationTimetable("ASN", "02-12-2026"),
    "/api/v1/stations/ASN/timetable?date=02-12-2026",
  );
  assertEquals(railkitPaths.stationByCode("NDLS"), "/api/v1/stations/NDLS");
  assertEquals(
    railkitPaths.stationAmenities("ASN"),
    "/api/v1/stations/ASN/amenities",
  );
  assertEquals(
    railkitPaths.stationsByName("new delhi"),
    "/api/v1/stations/search?name=new%20delhi",
  );
  assertEquals(
    railkitPaths.stationRoutes("NDLS", "CNB"),
    "/api/v1/stations/route/NDLS/CNB",
  );
  assertEquals(railkitPaths.trainByNumber("12345"), "/api/v1/trains/12345");
  assertEquals(
    railkitPaths.trainsByName("rajdhani"),
    "/api/v1/trains/search?name=rajdhani",
  );
});

Deno.test("RailKit path segments are escaped", () => {
  assertMatch(
    railkitPaths.search("NDLS/1", "BCT", "24-10-2026"),
    /NDLS%2F1\/BCT\?date=24-10-2026$/,
  );
});

Deno.test("RailKit train validation matches the current five-digit contract", () => {
  assertEquals(TRAIN_NO.test("12345"), true);
  assertEquals(TRAIN_NO.test("1234"), false);
  assertEquals(TRAIN_NO.test("123456"), false);
});
