export type Manual = { title: string; author: string | null; pages: number | null };

/// 직접 입력한 책 요청 검증. 어기면 null
export function parseManual(body: unknown): Manual | null {
  if (typeof body !== "object" || body === null) return null;
  const { title, author, pages } = body as Record<string, unknown>;
  if (typeof title !== "string") return null;
  const t = title.trim();
  if (t.length < 1 || t.length > 200) return null;
  let a: string | null = null;
  if (author != null) {
    if (typeof author !== "string") return null;
    a = author.trim() || null;
    if (a && a.length > 100) return null;
  }
  // 앱 입력칸(5자리)과 같은 상한. 넘기면 DB int 범위를 벗어나 502가 났다
  if (pages != null && !(Number.isInteger(pages) && (pages as number) >= 1 && (pages as number) <= 99999)) return null;
  return { title: t, author: a, pages: (pages as number | null | undefined) ?? null };
}

const GENRES = ["literature", "mystery", "sf_fantasy", "poetry", "humanities", "practical", "science"];

/// 장르 묶음 키 7개 중 하나만 받는다(app/lib/features/sound/sound_types.dart Genre.key와 같음)
export function parseGenre(g: unknown): string | null {
  return typeof g === "string" && GENRES.includes(g) ? g : null;
}

type Res = PromiseLike<{ error: unknown }>;
type Db = {
  from(table: string): { insert(v: Record<string, unknown>): Res; delete(): { eq(c: string, v: string): Res } };
};

/// 책 행과 내 서재(user_books)를 함께 만든다. 서재 저장이 실패하면 책 행을 지워 고아 행을 남기지 않는다.
/// 입력이 잘못되면 null
export async function createManual(db: Db, manual: unknown, genre: unknown, ownerId: string) {
  const parsed = parseManual(manual);
  const g = parseGenre(genre);
  if (!parsed || !g) return null;
  const row = { isbn: "manual-" + crypto.randomUUID(), ...parsed, owner_id: ownerId };
  const { error } = await db.from("books").insert(row);
  if (error) throw error;
  const { error: shelf } = await db.from("user_books").insert({ user_id: ownerId, isbn: row.isbn, genre: g });
  if (shelf) {
    await db.from("books").delete().eq("isbn", row.isbn);
    throw shelf;
  }
  return row;
}
