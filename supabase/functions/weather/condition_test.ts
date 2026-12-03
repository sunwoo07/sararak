import { assertEquals } from "jsr:@std/assert@1";
import { cellOf, validCoord, weatherOf } from "./condition.ts";

Deno.test("weatherOf", () => {
  assertEquals(weatherOf(800), "clear");
  assertEquals(weatherOf(801), "cloudy");
  assertEquals(weatherOf(804), "cloudy");
  assertEquals(weatherOf(741), "cloudy"); // 안개
  assertEquals(weatherOf(500), "rain");
  assertEquals(weatherOf(211), "rain"); // 뇌우
  assertEquals(weatherOf(301), "rain"); // 이슬비
  assertEquals(weatherOf(601), "snow");
});

Deno.test("cellOf", () => {
  assertEquals(cellOf(37.5665, 126.978), "37.5,126.9");
  assertEquals(cellOf(-33.86, 151.21), "-33.9,151.2");
});

Deno.test("validCoord: 범위 안 숫자만", () => {
  for (const [lat, lon] of [[37.5, 127], [90, 180], [-90, -180]]) assertEquals(validCoord(lat, lon), true);
  for (const [lat, lon] of [[91, 0], [0, 180.1], [-1e9, 0], ["37", 127], [null, 0]]) assertEquals(validCoord(lat, lon), false);
});
