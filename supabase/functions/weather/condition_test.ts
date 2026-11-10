import { assertEquals } from "jsr:@std/assert@1";
import { cellOf, weatherOf } from "./condition.ts";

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
