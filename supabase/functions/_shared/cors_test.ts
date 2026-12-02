import { assertEquals } from "jsr:@std/assert@1";
import { preflight } from "./cors.ts";

Deno.test("preflight", () => {
  const res = preflight(new Request("http://x", { method: "OPTIONS" }));
  assertEquals(res?.status, 200);
  assertEquals(res?.headers.get("Access-Control-Allow-Origin"), "*");
  assertEquals(preflight(new Request("http://x", { method: "POST" })), null);
});
