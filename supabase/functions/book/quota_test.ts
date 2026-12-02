import { assertEquals } from "jsr:@std/assert@1";
import { DAILY_LIMIT, overQuota } from "./quota.ts";

const rpc = (data: unknown, error: unknown = null) => ({ rpc: () => Promise.resolve({ data, error }) });

Deno.test("overQuota: 한도까지는 통과, 넘으면 막는다", async () => {
  assertEquals(await overQuota(rpc(DAILY_LIMIT), "u"), false);
  assertEquals(await overQuota(rpc(DAILY_LIMIT + 1), "u"), true);
});
Deno.test("overQuota: 카운터 에러면 통과", async () => {
  assertEquals(await overQuota(rpc(null, new Error("db")), "u"), false);
});
