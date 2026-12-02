// POST {q} → YES24 검색 결과, POST {isbn} → books에 upsert한 행, POST {manual, genre} → 직접 입력한 책 행(내 서재에도 넣음)
// YES24 Open API: https://developers.yes24.com/docs
import { createClient } from "npm:@supabase/supabase-js@2";
import { requireUser } from "../_shared/auth.ts";
import { cors, preflight } from "../_shared/cors.ts";
import { createManual } from "./manual.ts";
import { overQuota } from "./quota.ts";
import { cleanQuery, parseDetail, parseSearch } from "./yes24.ts";

const YES24 = "https://apis.yes24.com/v1";
const KEY = Deno.env.get("YES24_API_KEY")!;
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

/// 결과 없음(404)은 빈 응답, 잘못된 요청(400)은 null
async function yes24(path: string, params: Record<string, string>): Promise<unknown> {
  const res = await fetch(`${YES24}/${path}?${new URLSearchParams(params)}`, {
    headers: { "X-Api-Key": KEY },
  });
  if (res.status === 404) return {};
  if (res.status === 400) return null; // 검색어를 받지 않음
  if (!res.ok) throw new Error(`yes24 ${res.status}`);
  return await res.json();
}

async function search(raw: string) {
  const q = cleanQuery(raw);
  if (!q) return json({ items: [] });
  // 그래도 YES24가 거절하는 검색어는 결과 없음으로 본다
  const data = await yes24("goods/itemList", { query: q, category: "BOOK", pageSize: "20" });
  return json({ items: parseSearch(data) });
}

async function lookup(isbn: string) {
  if (!/^\d{13}$/.test(isbn)) return json({ error: "bad isbn" }, 400);
  const data = await yes24("goods/itemDetail", { searchType: "ISBN13", query: isbn, detail: "Y" });
  if (data === null) throw new Error("yes24 400");
  const row = parseDetail(data, isbn);
  if (!row) return json({ error: "not found" }, 404);
  const { error } = await admin.from("books").upsert(row);
  if (error) throw error;
  return json(row);
}

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  const userId = await requireUser(req, (jwt) => admin.auth.getUser(jwt));
  if (!userId) return json({ error: "unauthorized" }, 401);
  try {
    const body = await req.json();
    if (body.manual !== undefined) {
      const row = await createManual(admin, body.manual, body.genre, userId);
      return row ? json(row) : json({ error: "bad manual" }, 400);
    }
    const yes24Call = (typeof body.q === "string" && body.q.trim()) || typeof body.isbn === "string";
    if (yes24Call && (await overQuota(admin, userId))) return json({ error: "rate limited" }, 429);
    if (typeof body.q === "string" && body.q.trim()) return await search(body.q.trim());
    if (typeof body.isbn === "string") return await lookup(body.isbn);
    return json({ error: "q or isbn required" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "upstream failed" }, 502);
  }
});
