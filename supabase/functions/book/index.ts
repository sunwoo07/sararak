// POST {q} → YES24 검색 결과, POST {isbn} → books에 upsert한 행, POST {manual, genre} → 직접 입력한 책 행(내 서재에도 넣음)
// YES24 Open API: https://developers.yes24.com/docs
import { createClient } from "npm:@supabase/supabase-js@2";
import { requireUser } from "../_shared/auth.ts";
import { parseGenre, parseManual } from "./manual.ts";
import { parseDetail, parseSearch } from "./yes24.ts";

const YES24 = "https://apis.yes24.com/v1";
const KEY = Deno.env.get("YES24_API_KEY")!;
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

/// 결과 없음(404)은 빈 응답으로 본다
async function yes24(path: string, params: Record<string, string>): Promise<unknown> {
  const res = await fetch(`${YES24}/${path}?${new URLSearchParams(params)}`, {
    headers: { "X-Api-Key": KEY },
  });
  if (res.status === 404) return {};
  if (!res.ok) throw new Error(`yes24 ${res.status}`);
  return await res.json();
}

async function search(q: string) {
  const data = await yes24("goods/itemList", { query: q, category: "BOOK", pageSize: "20" });
  return json({ items: parseSearch(data) });
}

async function lookup(isbn: string) {
  if (!/^\d{13}$/.test(isbn)) return json({ error: "bad isbn" }, 400);
  const data = await yes24("goods/itemDetail", { searchType: "ISBN13", query: isbn, detail: "Y" });
  const row = parseDetail(data, isbn);
  if (!row) return json({ error: "not found" }, 404);
  const { error } = await admin.from("books").upsert(row);
  if (error) throw error;
  return json(row);
}

/// 책 행과 내 서재(user_books)를 함께 만든다. 서재 저장이 실패하면 책 행을 지워 고아 행을 남기지 않는다.
async function createManual(manual: unknown, genre: unknown, ownerId: string) {
  const parsed = parseManual(manual);
  const g = parseGenre(genre);
  if (!parsed || !g) return json({ error: "bad manual" }, 400);
  const row = { isbn: "manual-" + crypto.randomUUID(), ...parsed, owner_id: ownerId };
  const { error } = await admin.from("books").insert(row);
  if (error) throw error;
  const { error: shelf } = await admin
    .from("user_books")
    .insert({ user_id: ownerId, isbn: row.isbn, genre: g });
  if (shelf) {
    await admin.from("books").delete().eq("isbn", row.isbn);
    throw shelf;
  }
  return json(row);
}

Deno.serve(async (req) => {
  const userId = await requireUser(req, (jwt) => admin.auth.getUser(jwt));
  if (!userId) return json({ error: "unauthorized" }, 401);
  try {
    const body = await req.json();
    if (body.manual !== undefined) return await createManual(body.manual, body.genre, userId);
    if (typeof body.q === "string" && body.q.trim()) return await search(body.q.trim());
    if (typeof body.isbn === "string") return await lookup(body.isbn);
    return json({ error: "q or isbn required" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "upstream failed" }, 502);
  }
});
