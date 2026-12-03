// POST {lat, lon} → {weather}. 실패하면 {weather: null}(앱은 날씨 없이 진행). 좌표가 잘못되면 400, 한도를 넘으면 429.
import { createClient } from "npm:@supabase/supabase-js@2";
import { requireUser } from "../_shared/auth.ts";
import { cors, preflight } from "../_shared/cors.ts";
import { overQuota } from "../_shared/quota.ts";
import { cellOf, validCoord, weatherOf } from "./condition.ts";

const KEY = Deno.env.get("OPENWEATHER_API_KEY")!;
const TTL_MS = 30 * 60 * 1000;
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  const userId = await requireUser(req, (jwt) => admin.auth.getUser(jwt));
  if (!userId) return json({ error: "unauthorized" }, 401);
  try {
    const { lat, lon } = await req.json();
    if (!validCoord(lat, lon)) return json({ error: "lat, lon required" }, 400);
    const cell = cellOf(lat, lon);

    const { data: hit } = await admin.from("weather_cache")
      .select("weather, fetched_at").eq("cell", cell).maybeSingle();
    if (hit && Date.now() - Date.parse(hit.fetched_at) < TTL_MS) {
      return json({ weather: hit.weather });
    }
    // 캐시 적중은 세지 않고, OpenWeather를 부를 때만 센다
    if (await overQuota(admin, userId, "weather")) return json({ weather: null }, 429);

    // 칸 중심 좌표로 조회해 정확한 위치를 외부로 보내지 않는다
    const [cLat, cLon] = cell.split(",").map((x) => Number(x) + 0.05);
    const qs = new URLSearchParams({ lat: `${cLat}`, lon: `${cLon}`, appid: KEY });
    const res = await fetch(`https://api.openweathermap.org/data/2.5/weather?${qs}`);
    if (!res.ok) throw new Error(`openweather ${res.status}`);
    const id = (await res.json()).weather?.[0]?.id;
    if (typeof id !== "number") throw new Error("no condition id");

    const weather = weatherOf(id);
    await admin.from("weather_cache")
      .upsert({ cell, weather, fetched_at: new Date().toISOString() });
    return json({ weather });
  } catch (e) {
    console.error(e);
    return json({ weather: null });
  }
});
