export type Weather = "clear" | "cloudy" | "rain" | "snow";

// OpenWeatherMap condition id → 날씨 키
export function weatherOf(id: number): Weather {
  const group = Math.floor(id / 100);
  if (group === 2 || group === 3 || group === 5) return "rain";
  if (group === 6) return "snow";
  if (id === 800) return "clear";
  return "cloudy";
}

// 소수 첫째 자리로 내린 약 10km 칸. 캐시 키이자 정확한 위치를 남기지 않는 장치.
export function cellOf(lat: number, lon: number): string {
  const f = (x: number) => (Math.floor(x * 10) / 10).toFixed(1);
  return `${f(lat)},${f(lon)}`;
}

// 위경도 범위 검사. 범위 밖 좌표는 캐시 칸만 늘리고 OpenWeather 호출을 낭비한다
export const validCoord = (lat: unknown, lon: unknown): boolean =>
  typeof lat === "number" && typeof lon === "number" && Math.abs(lat) <= 90 && Math.abs(lon) <= 180;
