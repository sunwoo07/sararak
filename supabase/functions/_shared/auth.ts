type GetUser = (jwt: string) => Promise<{
  data: { user: { id: string } | null };
  error: unknown;
}>;

/// 함수 안에서 사용자 토큰을 직접 확인한다. 게이트웨이 verify_jwt 설정에 기대지 않는다.
/// 로그인한 사용자 id, 아니면 null.
export async function requireUser(req: Request, getUser: GetUser): Promise<string | null> {
  const m = /^Bearer (.+)$/.exec(req.headers.get("Authorization") ?? "");
  if (!m) return null;
  try {
    const { data, error } = await getUser(m[1]);
    return error || !data.user ? null : data.user.id;
  } catch {
    return null;
  }
}
