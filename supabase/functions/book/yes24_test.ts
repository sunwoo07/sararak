import { assertEquals } from "jsr:@std/assert@1";
import { cleanQuery, parseDetail, parseSearch } from "./yes24.ts";

// developers.yes24.com/docs 의 응답 구조: data.items[]
const item = {
  itemId: 123,
  title: "살인자의 기억법",
  author: "김영하",
  isbn13: "9788954651135",
  cover: "https://image.yes24.com/goods/123/XL",
  pages: 152,
  link: "https://www.yes24.com/product/goods/123",
  goodsSortNm: "국내도서",
};

Deno.test("parseSearch: ISBN13이 있는 항목만, 필요한 필드만", () => {
  const hits = parseSearch({
    data: { items: [item, { ...item, isbn13: "" }, { ...item, isbn13: null }] },
  });
  assertEquals(hits, [{
    isbn: "9788954651135",
    title: "살인자의 기억법",
    author: "김영하",
    cover_url: "https://image.yes24.com/goods/123/XL",
  }]);
});

Deno.test("parseSearch: 결과 없음", () => {
  assertEquals(parseSearch({ data: { items: [] } }), []);
  assertEquals(parseSearch({}), []);
});

Deno.test("parseDetail: books 행", () => {
  assertEquals(parseDetail({ data: { items: [item] } }, "9788954651135"), {
    isbn: "9788954651135",
    title: "살인자의 기억법",
    author: "김영하",
    cover_url: "https://image.yes24.com/goods/123/XL",
    category: "국내도서",
    pages: 152,
    link: "https://www.yes24.com/product/goods/123",
  });
});

Deno.test("parseDetail: 쪽수 없음, 0쪽은 null", () => {
  assertEquals(parseDetail({ data: { items: [{ ...item, pages: null }] } }, "9788954651135")?.pages, null);
  assertEquals(parseDetail({ data: { items: [{ ...item, pages: 0 }] } }, "9788954651135")?.pages, null);
});

Deno.test("parseDetail: 없는 책", () => {
  assertEquals(parseDetail({ data: { items: [] } }, "9788954651135"), null);
});

Deno.test("저자 이름 뒤의 역할 표기(저, 역 등)를 뗀다", () => {
  const one = (author: string) =>
    parseSearch({ data: { items: [{ ...item, author }] } })[0].author;
  assertEquals(one("김영하 저"), "김영하");
  assertEquals(one("キム.ヨンハ 저/吉川 なぎ 역"), "キム.ヨンハ, 吉川 なぎ");
  assertEquals(one("김영하,F. 스콧 피츠제럴드 저"), "김영하,F. 스콧 피츠제럴드");
  assertEquals(one("원신연"), "원신연");
});

Deno.test("cleanQuery: YES24가 거절하는 표식 문자를 지우고 나머지는 둔다", () => {
  assertEquals(cleanQuery('c++ & <a>"%#?'), "c++ & a #?");
  assertEquals(cleanQuery("  데미안  "), "데미안");
  assertEquals(cleanQuery('<">'), "");
});
