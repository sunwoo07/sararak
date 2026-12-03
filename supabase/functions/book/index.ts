// POST {q} → YES24 검색 결과, POST {isbn} → books에 upsert한 행, POST {manual, genre} → 직접 입력한 책 행(내 서재에도 넣음)
// YES24 Open API: https://developers.yes24.com/docs
import { createClient } from "npm:@supabase/supabase-js@2";
import { requireUser } from "../_shared/auth.ts";
import { preflight } from "../_shared/cors.ts";
import { overQuota } from "../_shared/quota.ts";
import { createManual } from "./manual.ts";
import { json, route } from "./route.ts";
import { parseDetail, parseSearch } from "./yes24.ts";

const YES24 = "https://apis.yes24.com/v1";
const KEY = Deno.env.get("YES24_API_KEY")!;
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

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

/// q는 route에서 cleanQuery를 거친 검색어
async function search(q: string) {
  // 그래도 YES24가 거절하는 검색어는 결과 없음으로 본다
  const data = await yes24("goods/itemList", { query: q, category: "BOOK", pageSize: "20" });
  return json({ items: parseSearch(data) });
}

async function lookup(isbn: string) {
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
    return await route(body ?? {}, {
      over: (kind) => overQuota(admin, userId, kind),
      search,
      lookup,
      manual: async (manual, genre) => {
        const row = await createManual(admin, manual, genre, userId);
        return row ? json(row) : json({ error: "bad manual" }, 400);
      },
    });
  } catch (e) {
    console.error(e);
    return json({ error: "upstream failed" }, 502);
  }
});
