/// 사용자별 하루(한국 날짜) 한도. yes24: 검색과 ISBN 조회(공용 하루 20,000회), manual: 직접 입력한 책 생성,
/// weather: OpenWeather 캐시 미스(공용 키 한도)
export const LIMITS = { yes24: 300, manual: 30, weather: 100 };
export type Kind = keyof typeof LIMITS;

type Rpc = {
  rpc(fn: string, args: { uid: string; kind: string }): PromiseLike<{ data: unknown; error: unknown }>;
};

/// 비싼 일을 하기 직전에 오늘 횟수를 1 올리고, 한도를 넘었으면 true. 카운터가 실패하면 막지 않는다.
export async function overQuota(db: Rpc, userId: string, kind: Kind): Promise<boolean> {
  const { data, error } = await db.rpc("bump_quota", { uid: userId, kind });
  if (error) {
    console.error("quota", kind, error);
    return false;
  }
  return typeof data === "number" && data > LIMITS[kind];
}
