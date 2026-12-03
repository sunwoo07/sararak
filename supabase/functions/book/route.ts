import { cors } from "../_shared/cors.ts";
import type { Kind } from "../_shared/quota.ts";
import { parseGenre, parseManual } from "./manual.ts";
import { cleanQuery } from "./yes24.ts";

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

type Deps = {
  over(kind: Kind): Promise<boolean>;
  search(q: string): Promise<Response>;
  lookup(isbn: string): Promise<Response>;
  manual(manual: unknown, genre: unknown): Promise<Response>;
};

/// 요청을 검증한 뒤에만 한도를 센다. 잘못된 요청은 YES24도 DB도 건드리지 않으니 깎지 않는다.
export async function route(body: Record<string, unknown>, d: Deps): Promise<Response> {
  const limited = () => json({ error: "rate limited" }, 429);
  if (body.manual !== undefined) {
    if (!parseManual(body.manual) || !parseGenre(body.genre)) return json({ error: "bad manual" }, 400);
    return (await d.over("manual")) ? limited() : await d.manual(body.manual, body.genre);
  }
  if (typeof body.q === "string" && body.q.trim()) {
    const q = cleanQuery(body.q.trim());
    if (!q) return json({ items: [] });
    return (await d.over("yes24")) ? limited() : await d.search(q);
  }
  if (typeof body.isbn === "string") {
    if (!/^\d{13}$/.test(body.isbn)) return json({ error: "bad isbn" }, 400);
    return (await d.over("yes24")) ? limited() : await d.lookup(body.isbn);
  }
  return json({ error: "q or isbn required" }, 400);
}
