import { assertEquals } from "jsr:@std/assert@1";
import { parseGenre, parseManual } from "./manual.ts";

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
