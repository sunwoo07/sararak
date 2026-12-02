export const DAILY_LIMIT = 300;

type Rpc = { rpc(fn: string, args: { uid: string }): PromiseLike<{ data: unknown; error: unknown }> };

/// YES24를 부르기 전에 오늘 횟수를 1 올리고, 한도를 넘었으면 true. 카운터가 실패하면 검색을 막지 않는다.
export async function overQuota(db: Rpc, userId: string): Promise<boolean> {
  const { data, error } = await db.rpc("bump_book_quota", { uid: userId });
  if (error) {
    console.error("book quota", error);
    return false;
  }
  return typeof data === "number" && data > DAILY_LIMIT;
}
