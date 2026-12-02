// deno-lint-ignore-file no-explicit-any -- 외부 응답을 여기서만 좁힌다
// YES24 Open API 응답(data.items[])을 앱이 쓰는 모양으로 바꾼다. 문서: https://developers.yes24.com/docs

export type Hit = { isbn: string; title: string; author: string; cover_url: string };
export type BookRow = {
  isbn: string;
  title: string;
  author: string | null;
  cover_url: string | null;
  category: string | null;
  pages: number | null;
  link: string | null;
};

const items = (json: any): any[] => Array.isArray(json?.data?.items) ? json.data.items : [];
/// "김영하 저", "A 저/B 역" → "김영하", "A, B"
const cleanAuthor = (a: unknown): string =>
  typeof a !== "string" ? "" : a
    .split("/")
    .map((p) => p.trim().replace(/\s+(저|역|글|그림|편|엮음|공저|감수|편저)$/, ""))
    .filter(Boolean)
    .join(", ");
const isIsbn13 = (v: unknown) => typeof v === "string" && /^\d{13}$/.test(v);

/// 책 제목에 쓰이지 않는 표식 문자를 공백으로 바꾼다. YES24는 `<a>"%` 같은 문자가 섞인 검색어를 400으로 거절한다.
export const cleanQuery = (q: string): string => q.replace(/[<>"'%\\`]/g, " ").replace(/\s+/g, " ").trim();

export function parseSearch(json: unknown): Hit[] {
  return items(json)
    .filter((it) => isIsbn13(it.isbn13))
    .map((it) => ({
      isbn: it.isbn13,
      title: it.title ?? "",
      author: cleanAuthor(it.author),
      cover_url: it.cover ?? "",
    }));
}

export function parseDetail(json: unknown, isbn: string): BookRow | null {
  const it = items(json)[0];
  if (!it) return null;
  return {
    isbn,
    title: it.title ?? "",
    author: cleanAuthor(it.author) || null,
    cover_url: it.cover ?? null,
    category: it.goodsSortNm ?? null,
    pages: typeof it.pages === "number" && it.pages > 0 ? it.pages : null,
    link: it.link ?? null,
  };
}
