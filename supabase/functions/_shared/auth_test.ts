import { assertEquals } from "jsr:@std/assert@1";
import { requireUser } from "./auth.ts";

const getUser = (jwt: string) =>
  Promise.resolve(
    jwt === "good"
      ? { data: { user: { id: "u1" } }, error: null }
      : { data: { user: null }, error: new Error("invalid") },
  );
const req = (auth?: string) =>
  new Request("http://x", { method: "POST", headers: auth ? { Authorization: auth } : {} });

Deno.test("requireUser", async () => {
  assertEquals(await requireUser(req(), getUser), null);
  assertEquals(await requireUser(req("x"), getUser), null);
  assertEquals(await requireUser(req("Bearer bad"), getUser), null);
  assertEquals(await requireUser(req("Bearer good"), getUser), "u1");
});
