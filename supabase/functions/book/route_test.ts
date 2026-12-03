import { assertEquals } from "jsr:@std/assert@1";
import type { Kind } from "../_shared/quota.ts";
import { route } from "./route.ts";

/// over가 불린 종류를 기록하는 가짜 의존성. limited면 한도 초과로 답한다
const deps = (limited = false) => {
  const counted: Kind[] = [];
  const ok = () => Promise.resolve(new Response("ok"));
  return {
    counted,
    over: (k: Kind) => (counted.push(k), Promise.resolve(limited)),
    search: ok,
    lookup: ok,
    manual: ok,
  };
};
const manual = { manual: { title: "책" }, genre: "poetry" };

Deno.test("route: YES24를 부르지 않는 잘못된 요청은 한도를 깎지 않는다", async () => {
  for (const [body, status] of [[{ isbn: "123" }, 400], [{ q: "<>%" }, 200], [{ q: " " }, 400], [{}, 400]] as const) {
    const d = deps();
    assertEquals((await route(body, d)).status, status);
    assertEquals(d.counted, []);
  }
});
Deno.test("route: 검색과 ISBN 조회는 yes24 한도를 센다", async () => {
  const d = deps();
  await route({ q: "어린 왕자" }, d);
  await route({ isbn: "9788932917245" }, d);
  assertEquals(d.counted, ["yes24", "yes24"]);
});
Deno.test("route: 직접 입력 책은 manual 한도를 세고, 넘으면 429", async () => {
  const d = deps();
  assertEquals((await route(manual, d)).status, 200);
  assertEquals(d.counted, ["manual"]);
  assertEquals((await route(manual, deps(true))).status, 429);
});
Deno.test("route: 잘못된 직접 입력은 한도를 깎지 않고 400", async () => {
  const d = deps();
  assertEquals((await route({ ...manual, genre: "novel" }, d)).status, 400);
  assertEquals((await route({ manual: { title: "a", pages: 2 ** 31 }, genre: "poetry" }, d)).status, 400);
  assertEquals(d.counted, []);
});
Deno.test("route: 한도를 넘은 검색은 429", async () => {
  assertEquals((await route({ q: "책" }, deps(true))).status, 429);
});
