/// 웹(Flutter web)에서 supabase.functions.invoke로 부를 때 필요한 CORS 헤더
export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/// 사전 요청(OPTIONS)이면 인증 전에 바로 응답한다
export const preflight = (req: Request) =>
  req.method === "OPTIONS" ? new Response("ok", { headers: cors }) : null;
