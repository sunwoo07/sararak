import { assertEquals } from "jsr:@std/assert@1";
import { genreOf } from "./genre.ts";

Deno.test("genreOf", () => {
  assertEquals(genreOf("국내도서>소설/시/희곡>추리/미스터리소설>한국 추리/미스터리소설"), "mystery");
  assertEquals(genreOf("국내도서>소설/시/희곡>과학소설(SF)>외국 과학소설"), "sf_fantasy");
  assertEquals(genreOf("국내도서>소설/시/희곡>판타지/환상문학>한국판타지/환상소설"), "sf_fantasy");
  assertEquals(genreOf("국내도서>소설/시/희곡>시>한국시"), "poetry");
  assertEquals(genreOf("국내도서>소설/시/희곡>한국소설>2000년대 이후 한국소설"), "literature");
  assertEquals(genreOf("국내도서>에세이>한국에세이"), "literature");
  assertEquals(genreOf("국내도서>과학>기초과학/교양과학"), "science");
  assertEquals(genreOf("국내도서>인문학>서양철학"), "humanities");
  assertEquals(genreOf("국내도서>역사>한국사 일반"), "humanities");
  assertEquals(genreOf("국내도서>사회과학>사회학"), "humanities");
  assertEquals(genreOf("국내도서>경제경영>재테크/투자"), "practical");
  assertEquals(genreOf("국내도서>자기계발>성공"), "practical");
  assertEquals(genreOf("국내도서>요리/살림"), "practical");
  assertEquals(genreOf("국내도서>만화>본격장르만화"), null);
  assertEquals(genreOf(""), null);
});
