import { assertEquals } from "jsr:@std/assert@1";
import { LIMITS, overQuota } from "./quota.ts";

const rpc = (data: unknown, error: unknown = null) => {
  const calls: unknown[] = [];
  return { calls, rpc: (fn: string, args: unknown) => (calls.push([fn, args]), Promise.resolve({ data, error })) };
};

Deno.test("overQuota: 종류마다 한도까지는 통과, 넘으면 막는다", async () => {
  for (const kind of ["yes24", "manual", "weather"] as const) {
    assertEquals(await overQuota(rpc(LIMITS[kind]), "u", kind), false);
    assertEquals(await overQuota(rpc(LIMITS[kind] + 1), "u", kind), true);
  }
});
Deno.test("overQuota: 종류를 bump_quota에 넘긴다", async () => {
  const db = rpc(1);
  await overQuota(db, "u", "weather");
  assertEquals(db.calls, [["bump_quota", { uid: "u", kind: "weather" }]]);
});
Deno.test("overQuota: 카운터 에러면 통과", async () => {
  assertEquals(await overQuota(rpc(null, new Error("db")), "u", "yes24"), false);
});
