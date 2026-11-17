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
  if (pages != null && !(Number.isInteger(pages) && (pages as number) >= 1)) return null;
  return { title: t, author: a, pages: (pages as number | null | undefined) ?? null };
}

const GENRES = ["literature", "mystery", "sf_fantasy", "poetry", "humanities", "practical", "science"];

/// 장르 묶음 키 7개 중 하나만 받는다(app/lib/features/sound/sound_types.dart Genre.key와 같음)
export function parseGenre(g: unknown): string | null {
  return typeof g === "string" && GENRES.includes(g) ? g : null;
}
