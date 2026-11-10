// deno-lint-ignore-file no-explicit-any -- 알라딘 응답은 스키마가 없다
// POST {q} → 알라딘 검색 결과, POST {isbn} → books에 upsert한 행
import { createClient } from "npm:@supabase/supabase-js@2";
import { requireUser } from "../_shared/auth.ts";
import { genreOf } from "./genre.ts";

const ALADIN = "https://www.aladin.co.kr/ttb/api";
const KEY = Deno.env.get("ALADIN_TTB_KEY")!;
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

async function aladin(path: string, params: Record<string, string>) {
  const qs = new URLSearchParams({
    ttbkey: KEY,
    output: "js",
    Version: "20131101",
    Cover: "Big",
    ...params,
  });
  const res = await fetch(`${ALADIN}/${path}?${qs}`);
  if (!res.ok) throw new Error(`aladin ${res.status}`);
  return await res.json();
}

async function search(q: string) {
  const data = await aladin("ItemSearch.aspx", {
    Query: q,
    QueryType: "Keyword",
    SearchTarget: "Book",
    MaxResults: "20",
  });
  const items = (data.item ?? [])
    .filter((it: any) => /^\d{13}$/.test(it.isbn13 ?? ""))
    .map((it: any) => ({
      isbn: it.isbn13,
      title: it.title,
      author: it.author ?? "",
      cover_url: it.cover ?? "",
    }));
  return json({ items });
}

async function lookup(isbn: string) {
  if (!/^\d{13}$/.test(isbn)) return json({ error: "bad isbn" }, 400);
  const data = await aladin("ItemLookUp.aspx", {
    ItemId: isbn,
    ItemIdType: "ISBN13",
    OptResult: "subInfo",
  });
  const it = data.item?.[0];
  if (!it) return json({ error: "not found" }, 404);
  const row = {
    isbn,
    title: it.title,
    author: it.author ?? null,
    cover_url: it.cover ?? null,
    category: it.categoryName ?? null,
    genre: genreOf(it.categoryName ?? ""),
    pages: it.subInfo?.itemPage > 0 ? it.subInfo.itemPage : null,
  };
  const { error } = await admin.from("books").upsert(row);
  if (error) throw error;
  return json(row);
}

Deno.serve(async (req) => {
  if (!(await requireUser(req, (jwt) => admin.auth.getUser(jwt)))) {
    return json({ error: "unauthorized" }, 401);
  }
  try {
    const body = await req.json();
    if (typeof body.q === "string" && body.q.trim()) return await search(body.q.trim());
    if (typeof body.isbn === "string") return await lookup(body.isbn);
    return json({ error: "q or isbn required" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "upstream failed" }, 502);
  }
});
