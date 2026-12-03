import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { createManual, parseGenre, parseManual } from "./manual.ts";

Deno.test("parseManual: 정상", () => {
  assertEquals(parseManual({ title: " 책 ", author: " ", pages: 320 }), { title: "책", author: null, pages: 320 });
});
Deno.test("parseManual: 제목 공백, 페이지 0이나 소수나 문자열은 null", () => {
  for (const b of [{ title: "  " }, { title: "a", pages: 0 }, { title: "a", pages: 1.5 }, { title: "a", pages: "3" }, null, "x"]) {
    assertEquals(parseManual(b), null);
  }
});
Deno.test("parseManual: 201자 제목은 null", () => assertEquals(parseManual({ title: "a".repeat(201) }), null));
Deno.test("parseManual: 101자 저자나 문자열이 아닌 저자는 null", () => {
  assertEquals(parseManual({ title: "a", author: "a".repeat(101) }), null);
  assertEquals(parseManual({ title: "a", author: 3 }), null);
});

Deno.test("parseGenre: 7개 키만", () => {
  assertEquals(parseGenre("poetry"), "poetry");
  for (const g of ["", "Poetry", "novel", 3, null, undefined]) assertEquals(parseGenre(g), null);
});

Deno.test("createManual: 서재 저장이 실패하면 같은 isbn의 책 행을 지우고 에러를 던진다", async () => {
  const shelfErr = new Error("user_books failed");
  const deleted: [string, string, string][] = [];
  let inserted = "";
  const db = {
    from: (table: string) => ({
      insert: (v: Record<string, unknown>) => {
        if (table === "books") inserted = v.isbn as string;
        return Promise.resolve({ error: table === "user_books" ? shelfErr : null });
      },
      delete: () => ({
        eq: (c: string, v: string) => {
          deleted.push([table, c, v]);
          return Promise.resolve({ error: null });
        },
      }),
    }),
  };
  const err = await assertRejects(() => createManual(db, { title: "책" }, "poetry", "u1"));
  assertEquals(err, shelfErr);
  assertEquals(deleted, [["books", "isbn", inserted]]);
});

Deno.test("parseManual: 페이지 99999까지, 넘으면 null(DB int 넘침으로 502가 나지 않게)", () => {
  assertEquals(parseManual({ title: "a", pages: 99999 })?.pages, 99999);
  for (const pages of [100000, 2 ** 31, Number.MAX_SAFE_INTEGER]) assertEquals(parseManual({ title: "a", pages }), null);
});
