// 알라딘 categoryName("국내도서>소설/시/희곡>시>한국시")을 장르 묶음 키로 바꾼다.
const RULES: [string, (seg: string) => boolean][] = [
  ["mystery", (s) => /추리|미스터리|스릴러|호러|공포/.test(s)],
  ["sf_fantasy", (s) => /과학소설|SF|판타지/.test(s)],
  ["poetry", (s) => s === "시" || /(한국|외국)시$/.test(s)],
  ["literature", (s) => /소설|에세이/.test(s) || s === "문학"],
  ["humanities", (s) => /인문|철학|역사|종교|사회과학|예술/.test(s)], // 사회과학은 과학보다 먼저
  ["science", (s) => /과학/.test(s)],
  ["practical", (s) => /경제|경영|자기계발|실용|요리|건강|취미/.test(s)],
];

export function genreOf(categoryName: string): string | null {
  const segs = categoryName.split(">").slice(1); // 첫 조각("국내도서")은 뺀다
  for (const [genre, match] of RULES) {
    if (segs.some(match)) return genre;
  }
  return null;
}
