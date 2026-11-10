# 독서 세션과 사운드 매칭 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 책을 등록하고, 장르와 날씨와 시간대로 고른 소리를 들으며 독서 세션을 진행하고, 끝내기 화면에서 페이지와 평가를 저장하는 데까지 실제로 동작하게 만든다.

**Architecture:** 매칭은 앱 안의 순수 Dart 함수(`features/sound`)가 JSON 규칙 파일로 계산한다. 외부 API(알라딘, OpenWeatherMap)는 Supabase Edge Function 두 개(`book`, `weather`)가 키를 숨기고 호출한다. 세션은 시작하는 순간 DB에 행을 만들어 두고(앱 종료 후 복구용), 재생은 `just_audio` 두 개(음악 목록, 환경음 반복)를 `audio_service` 핸들러로 감싼다.

**Tech Stack:** Flutter (FVM stable), flutter_riverpod 3, go_router, just_audio, audio_service, audio_session, geolocator, supabase_flutter, Supabase Edge Functions (Deno, TypeScript), Postgres.

**Spec:** `docs/PROJECT.md` (서비스 정의), `docs/TECH.md` (구현 규칙). 이 계획은 PROJECT.md "구현 우선순위" 1번만 다룬다. 홈, 기록, 서재는 다음 계획들에서 한다.

## Global Constraints

- UI 문구, 주석, 문서, 커밋 메시지에 가운뎃점을 쓰지 않는다.
- 선곡 이유는 글 없이 아이콘으로만. 이모지 금지. Flutter 기본 `Icons`만 쓴다(아이콘 패키지 추가 금지).
- 커밋은 Conventional Commits, 메시지는 한국어.
- 외부 API 키는 Edge Function secret으로만 둔다(`ALADIN_TTB_KEY`, `OPENWEATHER_API_KEY`). 앱 코드와 저장소에 넣지 않는다. 키 값은 사람에게 받아서 `supabase secrets set`으로 넣는다.
- 음원 라이선스: CC0 또는 CC BY만. NC 금지. CC BY는 `ATTRIBUTION.md`에 출처를 적는다.
- 읽은 시간 = `ended_at(또는 지금) - started_at - 멈춘 시간`. 타이머를 누적하지 않는다.
- 1분 미만 세션은 저장하지 않는다(끝낼 때 행을 지운다).
- 같은 세션 안에서 같은 곡을 반복하지 않는다. 목록을 다 돌면 다시 섞어서 처음부터.
- 무드, 장르, 날씨, 시간대 키는 아래 문자열을 DB, JSON, Dart, TypeScript 모두에서 그대로 쓴다.
  - 무드: `calm`(고요) `warm`(따스함) `dreamy`(몽환) `tense`(긴장) `dark`(어둠) `melancholy`(우수) `focus`(집중) `bright`(경쾌) `epic`(서사) `wonder`(경이)
  - 장르: `literature`(문학과 에세이) `mystery`(미스터리, 스릴러, 호러) `sf_fantasy`(SF와 판타지) `poetry`(시) `humanities`(인문, 철학, 역사) `practical`(경제, 실용, 자기계발) `science`(과학)
  - 날씨: `clear` `cloudy` `rain` `snow` / 시간대: `morning`(5~11시) `day`(11~17시) `evening`(17~21시) `night`(21~5시)
  - 환경음: `rain` `fireplace` `wind` `cafe` `birds` `crickets`
- 명령은 `app/`에서 `fvm flutter ...`로 실행한다.

## Review Focus

1. **위치 권한 거부, 날씨 조회 실패**: 세션은 멈추지 않고 날씨 없이 매칭한다. 칩에는 아이콘 두 개(장르, 시간대)만 보이고 환경음은 시간대로 고른다. (Task 4 테스트 `weather null`, Task 8 테스트)
2. **고른 무드에 곡이 없음, 곡이 아예 없음**: 무드에 곡이 없으면 전체 음악에서 섞어 재생한다. 음악이 0곡이면 LP와 재생 카드 없이 타이머만 돈다. (Task 4 `buildPlaylist` 테스트)
3. **재생 중 네트워크 끊김, 곡 URL 오류**: 앱이 죽지 않고 다음 곡으로 넘어간다. 타이머는 계속 간다. (Task 8 `SessionAudio` 테스트)
4. **페이지 입력이 이상함**: 빈칸은 페이지 미기록, 전체 페이지보다 크면 전체 페이지로 자른다, 음수는 받지 않는다, 시작 페이지보다 작아도 저장한다(다시 읽은 경우). (Task 10 테스트)
5. **앱이 꺼진 채 오래 지남**: 12시간 넘게 열린 세션을 복구하면 세션 화면 대신 끝내기 화면으로 가고, 끝난 시각은 마지막 곡 재생 시각 + 10분으로 잡는다(곡 기록이 없으면 시작 + 1분). (Task 5 테스트)

---

### Task 1: DB 마이그레이션

**Files:**
- Create: `supabase/migrations/20261110000000_session_sound.sql`

**Interfaces:**
- Produces (컬럼과 테이블, 이후 모든 Dart와 TS 코드가 이 이름을 쓴다):
  - `books.pages int`, `books.genre`는 장르 키 또는 null
  - `tracks.cover_url text`. `tracks.moods`는 음악이면 무드 키, 환경음이면 환경음 키
  - `user_books.current_page int not null default 0`
  - `reading_sessions`: `sound_rating`, `music_id`, `pages_read` 삭제. 추가: `liked boolean`(null = 평가 안 함), `start_page int`, `end_page int`, `paused_ms bigint not null default 0`, `paused_at timestamptz`, `ambient_key text`. 기존 `moods text[]`에는 고른 무드 1개, `weather`와 `time_of_day`는 위 키.
  - `session_tracks(session_id uuid references reading_sessions on delete cascade, position int, track_id uuid references tracks on delete set null, played_at timestamptz not null default now(), primary key (session_id, position))`. RLS: 세션 주인만 (`exists (select 1 from reading_sessions s where s.id = session_id and s.user_id = (select auth.uid()))`).
  - `weather_cache(cell text primary key, weather text not null, fetched_at timestamptz not null)`. RLS 켜고 정책 없음(service role만).

- [ ] **Step 1: 마이그레이션 작성.** 기존 `20261103000000_init.sql`은 이미 원격에 적용되어 있으니 고치지 않고 새 파일에 `alter table`로 쓴다. 체크 제약: `start_page`, `end_page`는 `>= 0`, `weather in ('clear','cloudy','rain','snow')`, `time_of_day in ('morning','day','evening','night')`.

- [ ] **Step 2: 원격 적용 전에 사람에게 확인받기.** 원격 DB를 바꾸는 작업이다. "원격 Supabase에 마이그레이션을 적용해도 될까요?"라고 묻고 허락을 받는다.

- [ ] **Step 3: 적용**

Run: `supabase db push`
Expected: `Applying migration 20261110000000_session_sound.sql...` 후 `Finished supabase db push.`

- [ ] **Step 4: 커밋**

```bash
git add supabase/migrations/20261110000000_session_sound.sql
git commit -m "feat(db): 세션 소리 기록과 페이지, 일시정지 컬럼 추가"
```

---

### Task 2: Edge Function `book` (알라딘 검색과 등록)

**Files:**
- Create: `supabase/functions/book/index.ts`, `supabase/functions/book/genre.ts`, `supabase/functions/book/genre_test.ts`

**Interfaces:**
- Produces:
  - `POST /functions/v1/book` body `{"q": string}` → `{"items": [{"isbn": string, "title": string, "author": string, "cover_url": string}]}` (알라딘 ItemSearch, 최대 20개, ISBN13 없는 항목 제외)
  - `POST /functions/v1/book` body `{"isbn": string}` → `books` 행 하나 `{isbn, title, author, cover_url, category, genre, pages}`. 알라딘 ItemLookUp(`OptResult=subInfo`의 `itemPage`)으로 받아 service role로 `books`에 upsert. 알라딘에 없으면 404.
  - `genreOf(categoryName: string): string | null` (`genre.ts`)

- [ ] **Step 0: Deno 설치 확인.** `deno --version`이 없으면 `brew install deno`.

- [ ] **Step 1: 실패하는 테스트 작성** (`genre_test.ts`)

```ts
import { assertEquals } from "jsr:@std/assert";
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
```

- [ ] **Step 2: 실패 확인**

Run: `deno test supabase/functions/book/genre_test.ts`
Expected: FAIL (`genre.ts` 없음)

- [ ] **Step 3: `genreOf` 구현.** `>`로 나눈 경로에서 위 순서대로 판정한다: 추리, 미스터리, 스릴러, 호러, 공포 → mystery / 과학소설, SF, 판타지 → sf_fantasy / 경로 조각이 정확히 `시`이거나 `한국시`, `외국시`로 끝남 → poetry / 소설, 에세이, 문학 → literature / 과학 → science / 인문, 철학, 역사, 종교, 사회과학, 예술 → humanities / 경제, 경영, 자기계발, 실용, 요리, 건강, 취미 → practical / 그 외 null. 첫 조각(`국내도서`)과 둘째 조각의 `소설/시/희곡`에 든 `시`는 poetry 판정에 쓰지 않는다.

- [ ] **Step 4: 통과 확인**

Run: `deno test supabase/functions/book/genre_test.ts`
Expected: `ok | 1 passed`

- [ ] **Step 5: `index.ts` 구현.** 인증된 사용자만(`Authorization` 헤더 없으면 401). 알라딘 응답은 `output=js&Version=20131101`. 표지는 `cover` 필드(`Cover=Big`). `SUPABASE_SERVICE_ROLE_KEY`로 upsert.

- [ ] **Step 6: 키 넣고 배포, 수동 확인.** 사람에게 알라딘 TTB 키를 받아 `supabase secrets set ALADIN_TTB_KEY=...`, `supabase functions deploy book`.

Run: `curl -s -X POST "$SUPABASE_URL/functions/v1/book" -H "Authorization: Bearer <로그인 사용자 access token>" -H "Content-Type: application/json" -d '{"q":"살인자의 기억법"}'`
Expected: `items`에 `"isbn"`이 13자리인 항목이 하나 이상

- [ ] **Step 7: 커밋**

```bash
git add supabase/functions/book
git commit -m "feat(book): 알라딘 검색과 등록 Edge Function 추가"
```

---

### Task 3: Edge Function `weather`

**Files:**
- Create: `supabase/functions/weather/index.ts`, `supabase/functions/weather/condition.ts`, `supabase/functions/weather/condition_test.ts`

**Interfaces:**
- Produces:
  - `POST /functions/v1/weather` body `{"lat": number, "lon": number}` → `{"weather": "clear"|"cloudy"|"rain"|"snow"}`. 조회 실패 시 `{"weather": null}`과 200(앱은 날씨 없이 진행).
  - `weatherOf(conditionId: number): "clear"|"cloudy"|"rain"|"snow"` (`condition.ts`)
  - `cellOf(lat: number, lon: number): string` → 소수 첫째 자리로 내린 `"37.5,127.0"` (약 10km 칸, 캐시 키이자 정확한 위치를 남기지 않는 장치)

- [ ] **Step 1: 실패하는 테스트**

```ts
Deno.test("weatherOf", () => {
  assertEquals(weatherOf(800), "clear");
  assertEquals(weatherOf(801), "cloudy");
  assertEquals(weatherOf(804), "cloudy");
  assertEquals(weatherOf(741), "cloudy"); // 안개
  assertEquals(weatherOf(500), "rain");
  assertEquals(weatherOf(211), "rain");   // 뇌우
  assertEquals(weatherOf(301), "rain");   // 이슬비
  assertEquals(weatherOf(601), "snow");
});
Deno.test("cellOf", () => {
  assertEquals(cellOf(37.5665, 126.978), "37.5,126.9");
  assertEquals(cellOf(-33.86, 151.21), "-33.9,151.2");
});
```

- [ ] **Step 2: 실패 확인** — `deno test supabase/functions/weather/condition_test.ts` → FAIL

- [ ] **Step 3: 구현.** 2xx, 3xx, 5xx → rain / 6xx → snow / 800 → clear / 그 외 → cloudy. `cellOf`는 `Math.floor(x * 10) / 10`을 `toFixed(1)`.

- [ ] **Step 4: 통과 확인** — `deno test supabase/functions/weather/condition_test.ts` → `2 passed`

- [ ] **Step 5: `index.ts` 구현.** `weather_cache`에서 같은 `cell`이 30분 안에 있으면 그 값을 돌려준다. 없으면 OpenWeatherMap Current Weather(`/data/2.5/weather`)의 `weather[0].id`로 계산해 upsert. 인증 없으면 401.

- [ ] **Step 6: 키 넣고 배포, 수동 확인.** 사람에게 키를 받아 `supabase secrets set OPENWEATHER_API_KEY=...`, `supabase functions deploy weather`. `curl`로 `{"lat":37.56,"lon":126.97}` 호출 → `{"weather":"..."}`.

- [ ] **Step 7: 커밋** — `feat(weather): 날씨 조회 Edge Function 추가`

---

### Task 4: 사운드 매칭 (순수 Dart)

**Files:**
- Create: `app/assets/sound_rules.json`, `app/lib/features/sound/sound_types.dart`, `app/lib/features/sound/matching.dart`, `app/test/sound/matching_test.dart`
- Modify: `app/pubspec.yaml` (`flutter: assets: - assets/sound_rules.json`)

**Interfaces:**
- Produces (`sound_types.dart`):
  - `enum Genre { literature, mystery, sfFantasy, poetry, humanities, practical, science }`, `enum Weather { clear, cloudy, rain, snow }`, `enum DayPart { morning, day, evening, night }`, `enum Mood { calm, warm, dreamy, tense, dark, melancholy, focus, bright, epic, wonder }`. 각 enum에 `String get key`(Global Constraints의 문자열)와 `static X? fromKey(String?)`, `IconData get icon`.
  - `DayPart dayPartOf(DateTime local)`
  - `class Track { final String id; final String kind; final String title; final String? artist; final String url; final String? coverUrl; final List<String> moods; }` + `factory Track.fromRow(Map<String, dynamic> row, String Function(String path) publicUrl)`
- Produces (`matching.dart`):
  - `class SoundRules { factory SoundRules.fromJson(Map<String, dynamic>); Map<Mood, double> score(Genre genre, Weather? weather, DayPart part, Map<Mood, double> userWeights); }`
  - `Mood pickMood(Map<Mood, double> scores, Random rng)`
  - `String pickAmbient(Weather? weather, DayPart part, Random rng)`
  - `Map<Mood, double> ratingWeights(Iterable<({Mood mood, bool liked})> ratings)`
  - `List<Track> buildPlaylist(List<Track> catalog, Mood mood, Random rng)`

- [ ] **Step 1: 규칙 파일 작성** (`app/assets/sound_rules.json`, PROJECT.md 표 그대로)

```json
{
  "genre": {
    "literature": {"warm": 2, "melancholy": 2, "calm": 1},
    "mystery": {"tense": 3, "dark": 2},
    "sf_fantasy": {"wonder": 2, "epic": 2, "dreamy": 1},
    "poetry": {"calm": 2, "melancholy": 1, "dreamy": 1},
    "humanities": {"focus": 2, "epic": 1, "calm": 1},
    "practical": {"focus": 2, "bright": 2},
    "science": {"focus": 2, "wonder": 2}
  },
  "weather": {
    "clear": {"bright": 1, "warm": 1},
    "cloudy": {"melancholy": 1, "calm": 1},
    "rain": {"melancholy": 1, "calm": 1, "dreamy": 1},
    "snow": {"calm": 1, "warm": 1, "dreamy": 1}
  },
  "day_part": {
    "morning": {"bright": 1, "focus": 1},
    "day": {"focus": 1, "warm": 1},
    "evening": {"warm": 1, "melancholy": 1},
    "night": {"calm": 1, "dreamy": 1, "dark": 1}
  }
}
```

- [ ] **Step 2: 실패하는 테스트** (`matching_test.dart`, 규칙은 `File('assets/sound_rules.json')`로 읽는다)

```dart
test('미스터리, 비, 밤 → 긴장과 어둠 동점 3', () {
  final s = rules.score(Genre.mystery, Weather.rain, DayPart.night, {});
  expect(s[Mood.tense], 3);
  expect(s[Mood.dark], 3);
  expect(s.values.reduce(max), 3);
});
test('weather null이면 날씨 점수 없이 계산', () {
  final s = rules.score(Genre.literature, null, DayPart.morning, {});
  expect(s[Mood.warm], 2);
  expect(s[Mood.bright], 1);
});
test('pickMood는 최고점 동점 중에서만 고른다', () {
  final picks = {for (var i = 0; i < 50; i++) pickMood({Mood.tense: 3, Mood.dark: 3, Mood.calm: 2}, Random(i))};
  expect(picks, {Mood.tense, Mood.dark});
});
test('ratingWeights: 좋아요 +0.5, 별로 -0.5, 무드별 ±2로 자른다', () {
  final w = ratingWeights([
    for (var i = 0; i < 6; i++) (mood: Mood.calm, liked: true),
    (mood: Mood.dark, liked: false),
  ]);
  expect(w[Mood.calm], 2.0);
  expect(w[Mood.dark], -0.5);
});
test('사용자 가중치가 점수에 더해진다', () {
  final s = rules.score(Genre.mystery, Weather.rain, DayPart.night, {Mood.dark: 0.5});
  expect(pickMood(s, Random(0)), Mood.dark);
});
test('pickAmbient', () {
  expect(pickAmbient(Weather.rain, DayPart.day, Random(0)), 'rain');
  expect(pickAmbient(Weather.snow, DayPart.night, Random(0)), 'fireplace');
  expect(pickAmbient(Weather.cloudy, DayPart.morning, Random(0)), 'wind');
  expect(pickAmbient(Weather.clear, DayPart.evening, Random(0)), 'cafe');
  expect({'crickets', 'fireplace'}, contains(pickAmbient(Weather.clear, DayPart.night, Random(0))));
  expect({'cafe', 'birds'}, contains(pickAmbient(null, DayPart.morning, Random(0))));
});
test('buildPlaylist: 무드 곡만 섞어서, 없으면 전체 음악', () {
  final p = buildPlaylist(catalog, Mood.calm, Random(0));
  expect(p.every((t) => t.kind == 'music' && t.moods.contains('calm')), isTrue);
  expect(p.map((t) => t.id).toSet().length, p.length);
  expect(buildPlaylist(catalog, Mood.epic, Random(0)).length, catalog.where((t) => t.kind == 'music').length);
  expect(buildPlaylist([], Mood.calm, Random(0)), isEmpty);
});
test('dayPartOf 경계', () {
  expect(dayPartOf(DateTime(2026, 1, 1, 4, 59)), DayPart.night);
  expect(dayPartOf(DateTime(2026, 1, 1, 5)), DayPart.morning);
  expect(dayPartOf(DateTime(2026, 1, 1, 11)), DayPart.day);
  expect(dayPartOf(DateTime(2026, 1, 1, 17)), DayPart.evening);
  expect(dayPartOf(DateTime(2026, 1, 1, 21)), DayPart.night);
});
```

`catalog`는 테스트 안에서 만든 `Track` 몇 개(calm 음악 2곡, dark 음악 1곡, rain 환경음 1개, epic 곡 없음).

- [ ] **Step 3: 실패 확인** — `fvm flutter test test/sound/matching_test.dart` → FAIL (파일 없음)

- [ ] **Step 4: 구현.** `pickAmbient` 순서: rain → `rain` / snow → `fireplace` / cloudy → `wind` / 나머지(clear 또는 null)는 시간대로: morning과 day → `cafe`나 `birds` 중 무작위, evening → `cafe`, night → `crickets`나 `fireplace` 중 무작위. 아이콘(`icon` getter): literature `auto_stories`, mystery `search`, sfFantasy `rocket_launch`, poetry `edit_note`, humanities `account_balance`, practical `trending_up`, science `science` / clear `wb_sunny`, cloudy `cloud`, rain `umbrella`, snow `ac_unit` / morning `wb_twilight`, day `light_mode`, evening `nights_stay`, night `dark_mode`.

- [ ] **Step 5: 통과 확인** — `fvm flutter test test/sound/matching_test.dart` → `All tests passed!`

- [ ] **Step 6: 커밋** — `feat(sound): 무드 점수 매칭과 환경음 선택 추가`

---

### Task 5: 세션 시간 계산과 오래된 세션 처리 (순수 Dart)

**Files:**
- Create: `app/lib/features/session/session_clock.dart`, `app/test/session/session_clock_test.dart`

**Interfaces:**
- Produces:
  - `Duration readTime({required DateTime startedAt, required int pausedMs, DateTime? pausedAt, required DateTime now})` — 멈춘 상태면 `pausedAt`까지만 센다.
  - `const staleAfter = Duration(hours: 12);`
  - `DateTime staleEndAt({required DateTime startedAt, DateTime? lastPlayedAt})` — `lastPlayedAt + 10분`, 없으면 `startedAt + 1분`.
  - `const minSession = Duration(minutes: 1);`

- [ ] **Step 1: 실패하는 테스트**

```dart
final t0 = DateTime.utc(2026, 11, 10, 20);
test('멈춘 시간을 뺀다', () {
  expect(readTime(startedAt: t0, pausedMs: 5 * 60000, now: t0.add(const Duration(minutes: 47))), const Duration(minutes: 42));
});
test('멈춘 상태면 pausedAt에서 시간이 멈춘다', () {
  expect(readTime(startedAt: t0, pausedMs: 0, pausedAt: t0.add(const Duration(minutes: 10)), now: t0.add(const Duration(hours: 3))), const Duration(minutes: 10));
});
test('오래된 세션의 끝 시각', () {
  expect(staleEndAt(startedAt: t0, lastPlayedAt: t0.add(const Duration(minutes: 50))), t0.add(const Duration(minutes: 60)));
  expect(staleEndAt(startedAt: t0), t0.add(const Duration(minutes: 1)));
});
```

- [ ] **Step 2: 실패 확인** — `fvm flutter test test/session/session_clock_test.dart` → FAIL
- [ ] **Step 3: 구현**
- [ ] **Step 4: 통과 확인** — `All tests passed!`
- [ ] **Step 5: 커밋** — `feat(session): 읽은 시간 계산 추가`

---

### Task 6: 개발용 음원 등록 도구

**Files:**
- Create: `tools/tracks/analyze.py`, `tools/tracks/requirements.txt` (`librosa`), `tools/tracks/manifest.example.csv`, `ATTRIBUTION.md`
- Modify: `docs/TECH.md` "명령어"에 도구 실행법 한 줄

**Interfaces:**
- Consumes: Task 1의 `tracks` 컬럼.
- Produces: `python tools/tracks/analyze.py <manifest.csv> <audio_dir> > seed.sql`. manifest 열: `file,kind,title,artist,license,source_url,cover_url,moods`(moods는 `;`로 구분). 출력은 `tracks`에 넣는 `insert ... on conflict (storage_path) do update` 문. `storage_path`는 `music/<file>` 또는 `ambient/<file>`. 음악만 librosa로 `tempo`(`beat.beat_track`), `energy`(RMS 평균), `brightness`(spectral centroid 평균)를 채운다.

- [ ] **Step 1: 스크립트 작성.** 입력 검증: `license`가 `CC0`, `CC BY`가 아니면 그 줄에서 멈추고 오류(NC 차단). `kind=music`인데 moods에 무드 키가 아닌 값이 있으면 오류, `kind=ambient`면 환경음 키만 허용.
- [ ] **Step 2: 잘못된 줄 거부 확인.** license가 `CC BY-NC`인 한 줄짜리 manifest로 실행 → 0이 아닌 종료 코드와 해당 줄 번호가 담긴 오류.
- [ ] **Step 3: 개발용 곡 넣기.** 사람에게 확인받고 진행한다: 곡 고르는 팀원의 목록이 아직 없으면 Incompetech에서 무드마다 1곡 이상, Freesound CC0 환경음 6종을 받아 manifest를 만든다. 파일은 대시보드에서 `tracks` 버킷에 올리고, `seed.sql`은 SQL Editor에서 실행한다. CC BY 곡은 `ATTRIBUTION.md`에 "제목, 작가, 출처 URL, 라이선스" 한 줄씩.
- [ ] **Step 4: 확인** — SQL Editor에서 `select kind, count(*) from tracks group by kind;` → music 10 이상, ambient 6 이상.
- [ ] **Step 5: 커밋** (`seed.sql`과 음원 파일은 커밋하지 않는다) — `chore(tracks): 음원 분석과 등록 도구 추가`

---

### Task 7: 책 등록과 임시 홈

**Files:**
- Create: `app/lib/features/library/book_repository.dart`, `app/lib/features/library/add_book_screen.dart`, `app/lib/features/library/temp_home_screen.dart`, `app/test/library/add_book_screen_test.dart`
- Modify: `app/lib/router.dart` (`_HomePlaceholder` 삭제, `/` → `TempHomeScreen`, `/add` → `AddBookScreen`)

**Interfaces:**
- Consumes: Task 2의 `book` 함수, Task 4의 `Genre`.
- Produces (`book_repository.dart`):
  - `class BookHit { isbn, title, author, coverUrl }`, `class MyBook { isbn, title, author?, coverUrl?, pages?, Genre? genre, int currentPage, DateTime? finishedAt }` (`genre`는 `user_books.genre ?? books.genre`)
  - `Future<List<BookHit>> searchBooks(String q)`, `Future<void> addBook(String isbn, {Genre? genre})`(함수 호출로 `books` 확보 후 `user_books` insert, 이미 있으면 그대로 둔다), `Future<List<MyBook>> myReadingBooks()`(finished_at null, 최근 세션 순)

- [ ] **Step 1: 실패하는 위젯 테스트.** `AddBookScreen`이 `searchBooks`와 `addBook`을 생성자 인자로 받게 해서 가짜를 넣는다.

```dart
testWidgets('장르를 모르는 책을 고르면 장르 선택을 먼저 묻는다', (tester) async {
  Genre? saved;
  await tester.pumpWidget(MaterialApp(home: AddBookScreen(
    search: (_) async => [BookHit(isbn: '9791190090018', title: '어떤 만화', author: 'A', coverUrl: '')],
    lookupGenre: (_) async => null,
    add: (isbn, {genre}) async => saved = genre,
  )));
  await tester.enterText(find.byType(TextField), '어떤');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  await tester.tap(find.text('어떤 만화'));
  await tester.pumpAndSettle();
  expect(find.text('어떤 분위기의 책인가요?'), findsOneWidget);
  await tester.tap(find.byIcon(Genre.mystery.icon));
  await tester.pumpAndSettle();
  expect(saved, Genre.mystery);
});
```

`lookupGenre(isbn) -> Future<Genre?>`는 `book` 함수의 isbn 조회 결과 `genre`. 장르를 알면 바로 `add(isbn)`.

- [ ] **Step 2: 실패 확인** — `fvm flutter test test/library/add_book_screen_test.dart` → FAIL
- [ ] **Step 3: 구현.** 장르 선택 시트는 장르 7개를 아이콘과 한국어 이름으로 보여준다(이 화면은 선곡 이유 칩이 아니라 사용자가 고르는 화면이라 글을 붙인다). 임시 홈은 읽는 중인 책 목록(표지, 제목)과 "책 추가" 버튼. 책을 누르면 `/session/<isbn>`. 파일 맨 위 주석: `// shortcut: 홈 계획(우선순위 2) 전까지 쓰는 임시 화면, 홈 구현 시 삭제`.
- [ ] **Step 4: 통과 확인** — `All tests passed!`
- [ ] **Step 5: 실기기 확인.** `fvm flutter run --dart-define-from-file=.env` → 로그인 → 책 추가 → 검색 → 등록 → 임시 홈에 표지가 보인다.
- [ ] **Step 6: 커밋** — `feat(library): 책 검색과 등록, 임시 홈 추가`

---

### Task 8: 세션 오디오와 저장소

**Files:**
- Create: `app/lib/features/sound/session_audio.dart`, `app/lib/features/session/session_repository.dart`, `app/lib/features/session/session_controller.dart`, `app/lib/features/sound/location_weather.dart`, `app/test/sound/session_audio_test.dart`
- Modify: `app/lib/main.dart` (`AudioService.init`으로 핸들러 생성, `AudioSession`을 `music` 설정)

**Interfaces:**
- Consumes: Task 4 전부, Task 5 `readTime`, `staleAfter`, `staleEndAt`, Task 7 `MyBook`.
- Produces:
  - `session_audio.dart`: `class SessionAudio extends BaseAudioHandler { SessionAudio({AudioPlayer? music, AudioPlayer? ambient}); Future<void> start(List<Track> playlist, Track? ambient); Future<void> setMusicOn(bool on); Future<void> pauseAll(); Future<void> resumeAll(); Future<void> stopAll(); Stream<Track?> get currentTrack; Stream<bool> get musicPlaying; }`. 음악은 `ConcatenatingAudioSource` 대신 곡 하나씩 `setUrl`하고 끝나면 다음 곡(목록 끝이면 다시 섞어서 처음, 직전 곡과 같은 곡이 처음에 오지 않게). 곡 로드나 재생 오류는 잡아서 다음 곡으로. 환경음은 `LoopMode.one`, 볼륨 0.35. `resumeAll`은 `setMusicOn(false)` 상태면 음악은 다시 켜지 않는다.
  - `location_weather.dart`: `Future<Weather?> currentWeather()` — 권한 거부, 위치 실패, 함수 실패, 5초 초과는 모두 null. `LocationAccuracy.low`.
  - `session_repository.dart`: `class SessionRow { id, isbn, startedAt, pausedMs, pausedAt, startPage, mood, weather, dayPart, ambientKey }`; `Future<SessionRow> createSession({isbn, startPage, Mood mood, Weather? weather, DayPart part, String ambientKey})`; `Future<void> appendTrack(String sessionId, int position, String trackId)`; `Future<void> setPaused(String id, {DateTime? pausedAt, required int pausedMs})`; `Future<SessionRow?> openSession()`(ended_at null 중 최신); `Future<DateTime?> lastPlayedAt(String id)`; `Future<void> finish(String id, {required DateTime endedAt, int? endPage, bool? liked})`; `Future<void> discard(String id)`; `Future<void> setCurrentPage(String isbn, int page)`; `Future<void> markFinished(String isbn)`; `Future<List<({Mood mood, bool liked})>> myRatings()`; `Future<List<Track>> catalog()`.
  - `session_controller.dart`: Riverpod `NotifierProvider<SessionController, SessionState>`. `SessionState { SessionRow row; MyBook book; Track? track; bool musicOn; bool paused; }`. 메서드: `Future<void> begin(MyBook book)`(날씨 조회 → `myRatings`로 가중치 → `score` → `pickMood` → `buildPlaylist` → `pickAmbient` → `createSession` → `start`), `Future<void> restore(SessionRow row, MyBook book)`(같은 무드로 새 목록, 같은 환경음 키), `togglePause()`, `toggleMusic()`, `Future<void> stop()`(오디오 정지만, 저장은 Task 10). 새 곡이 시작될 때마다 `appendTrack`.

- [ ] **Step 1: 실패하는 테스트** (`session_audio_test.dart`). `AudioPlayer` 대신 쓸 가짜는 `just_audio`의 `AudioPlayer`를 상속하지 말고, `SessionAudio`가 받는 최소 인터페이스 `abstract class Player { Future<void> setUrl(String); Future<void> play(); Future<void> pause(); Future<void> stop(); Future<void> setVolume(double); Future<void> setLoopMode(LoopMode); Stream<ProcessingState> get processingStateStream; }`를 `session_audio.dart`에 두고 실제 구현은 `AudioPlayer`를 감싼다. 위 생성자 인자 타입도 `Player?`로 한다.

```dart
test('곡 로드가 실패하면 다음 곡으로 넘어간다', () async {
  final music = FakePlayer(failUrls: {'u1'});
  final audio = SessionAudio(music: music, ambient: FakePlayer());
  final seen = <String?>[];
  audio.currentTrack.listen((t) => seen.add(t?.id));
  await audio.start([track('1', 'u1'), track('2', 'u2')], null);
  await pumpEventQueue();
  expect(seen.last, '2');
  expect(music.playing, isTrue);
});
test('음악만 끈 상태에서 resumeAll은 음악을 켜지 않는다', () async {
  final music = FakePlayer(), ambient = FakePlayer();
  final audio = SessionAudio(music: music, ambient: ambient);
  await audio.start([track('1', 'u1')], track('a', 'ua'));
  await audio.setMusicOn(false);
  await audio.pauseAll();
  await audio.resumeAll();
  expect(music.playing, isFalse);
  expect(ambient.playing, isTrue);
});
test('목록을 다 돌면 다시 섞되 직전 곡으로 시작하지 않는다', () async {
  final music = FakePlayer();
  final audio = SessionAudio(music: music, ambient: FakePlayer());
  await audio.start([track('1', 'u1'), track('2', 'u2')], null);
  music.complete(); await pumpEventQueue();
  final last = music.url;
  music.complete(); await pumpEventQueue();
  expect(music.url, isNot(last));
});
test('곡이 0개면 음악 플레이어를 건드리지 않는다', () async {
  final music = FakePlayer();
  await SessionAudio(music: music, ambient: FakePlayer()).start([], null);
  expect(music.url, isNull);
});
```

- [ ] **Step 2: 실패 확인** — `fvm flutter test test/sound/session_audio_test.dart` → FAIL
- [ ] **Step 3: 구현** (위 Interfaces대로)
- [ ] **Step 4: 통과 확인** — `All tests passed!`
- [ ] **Step 5: 분석 통과** — `fvm flutter analyze` → `No issues found!`
- [ ] **Step 6: 커밋** — `feat(session): 세션 오디오와 저장소, 컨트롤러 추가`

---

### Task 9: 독서 세션 화면

**Files:**
- Create: `app/lib/features/session/session_screen.dart`, `app/lib/features/session/lp_disc.dart`, `app/test/session/session_screen_test.dart`
- Modify: `app/lib/router.dart` (`/session/:isbn`), `app/lib/features/library/temp_home_screen.dart` (진입 시 `openSession()`이 있으면: 시작 후 `staleAfter`를 넘었으면 `finish`할 끝 시각을 `staleEndAt`으로 정해 `/session/end`로, 아니면 `restore` 후 `/session/<isbn>`)

**Interfaces:**
- Consumes: Task 8 `SessionController`, `SessionState`, Task 4 enum의 `icon`, Task 5 `readTime`.
- Produces: `LpDisc({required String? coverUrl, required Color fallback, required bool spinning, double size = 64})`. 무드 색(`Color get color` on `Mood`, `sound_types.dart`에 추가): calm `0xFF9FB3C8`, warm `0xFFD9A441`, dreamy `0xFFB9A7D9`, tense `0xFF1F5C5C`, dark `0xFF2B2B2E`, melancholy `0xFF8A8F96`, focus `0xFF7A8450`, bright `0xFFE8D44D`, epic `0xFF7A2E3A`, wonder `0xFF2E3A6B`.

- [ ] **Step 1: 실패하는 위젯 테스트.** 컨트롤러를 가짜 상태로 override.

```dart
testWidgets('선곡 이유는 아이콘만, 날씨가 없으면 두 개', (tester) async {
  await pumpSession(tester, weather: null, part: DayPart.night, genre: Genre.mystery);
  expect(find.byIcon(Genre.mystery.icon), findsOneWidget);
  expect(find.byIcon(DayPart.night.icon), findsOneWidget);
  expect(find.byIcon(Weather.rain.icon), findsNothing);
});
testWidgets('뒤로 가기로 세션을 벗어나지 않는다', (tester) async {
  await pumpSession(tester);
  await tester.binding.handlePopRoute();
  await tester.pump();
  expect(find.byType(SessionScreen), findsOneWidget);
});
testWidgets('곡이 없으면 LP와 재생 카드가 없다', (tester) async {
  await pumpSession(tester, track: null, noMusic: true);
  expect(find.byType(LpDisc), findsNothing);
});
testWidgets('세션 일시정지와 음악 끄기는 각자 컨트롤러를 부른다', (tester) async {
  final c = await pumpSession(tester);
  await tester.tap(find.byKey(const Key('pause-session')));
  await tester.tap(find.byKey(const Key('toggle-music')));
  expect(c.calls, ['togglePause', 'toggleMusic']);
});
```

- [ ] **Step 2: 실패 확인** — `fvm flutter test test/session/session_screen_test.dart` → FAIL
- [ ] **Step 3: 구현.** 화면 배치는 PROJECT.md "독서 세션" 그대로: 표지(뒤 오른쪽 아래로 LP가 반쯤 나옴), 제목, 저자, 큰 읽은 시간(1초마다 `readTime`으로 다시 그림), 재생 카드(위에 아이콘 칩, 아래 곡 이름과 환경음 이름, `toggle-music` 버튼), 타이머 옆 `pause-session` 버튼, "읽기 끝내기" 버튼(→ `/session/end`). `PopScope(canPop: false)`. 탭 바 없음. LP는 `RotationTransition`, 한 바퀴 4초, `spinning`이 false면 그 각도에서 멈춘다. 커버 없으면 `Mood.color` 원.
- [ ] **Step 4: 통과 확인** — `All tests passed!`
- [ ] **Step 5: 실기기 확인.** 책을 눌러 세션 시작 → 소리가 나오고 LP가 돈다 → 음악 끄기: LP 멈춤, 시간 계속 → 세션 일시정지: 시간 멈춤 → 화면 끄고 1분 뒤 켜기: 소리와 시간 계속 → 앱을 강제 종료 후 다시 열기: 같은 세션으로 돌아온다. 위치 권한을 거부한 상태로도 한 번 해서 아이콘 두 개만 보이는지 본다.
- [ ] **Step 6: 커밋** — `feat(session): 독서 세션 화면과 LP 애니메이션 추가`

---

### Task 10: 읽기 끝내기 화면

**Files:**
- Create: `app/lib/features/session/end_screen.dart`, `app/lib/features/session/end_input.dart`, `app/test/session/end_input_test.dart`, `app/test/session/end_screen_test.dart`
- Modify: `app/lib/router.dart` (`/session/end`)

**Interfaces:**
- Consumes: Task 8 `finish`, `discard`, `SessionController.stop`, Task 5 `readTime`, `minSession`, Task 7 `MyBook`.
- Produces:
  - `int? parseEndPage(String text, {int? totalPages})` — 빈칸 null, 숫자 아님 null, 음수 null, `totalPages`보다 크면 `totalPages`.
  - 저장 규칙 함수 `Future<void> saveSession({required SessionRepository repo, required SessionRow row, required MyBook book, required DateTime endedAt, int? endPage, bool? liked})`: 읽은 시간이 `minSession` 미만이면 `discard`. 아니면 `finish`, `endPage`가 있으면 `user_books.current_page = endPage`, `endPage >= book.pages`면 `user_books.finished_at = now()`(완독 리뷰 화면은 다음 계획). 두 번 눌러도 한 번만 저장(버튼 비활성화).

- [ ] **Step 1: 실패하는 테스트** (`end_input_test.dart`)

```dart
test('parseEndPage', () {
  expect(parseEndPage(''), isNull);
  expect(parseEndPage('abc'), isNull);
  expect(parseEndPage('-3'), isNull);
  expect(parseEndPage('158', totalPages: 280), 158);
  expect(parseEndPage('300', totalPages: 280), 280);
  expect(parseEndPage('40', totalPages: 280), 40); // 시작 페이지보다 작아도 저장
});
```

`end_screen_test.dart`:

```dart
testWidgets('건너뛰기는 시간만 저장하고 페이지와 평가는 비운다', (tester) async {
  final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
  expect(find.widgetWithText(TextField, '120'), findsOneWidget);
  await tester.tap(find.byIcon(Icons.thumb_up));
  await tester.tap(find.text('건너뛰기'));
  await tester.pumpAndSettle();
  expect(calls.single, (endPage: null, liked: null));
});
testWidgets('저장은 입력값과 좋아요를 보낸다', (tester) async {
  final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
  await tester.enterText(find.byType(TextField), '158');
  await tester.tap(find.byIcon(Icons.thumb_up));
  await tester.tap(find.text('저장'));
  await tester.pumpAndSettle();
  expect(calls.single, (endPage: 158, liked: true));
});
testWidgets('저장을 두 번 눌러도 한 번만 저장', (tester) async {
  final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
  await tester.tap(find.text('저장'));
  await tester.tap(find.text('저장'));
  await tester.pumpAndSettle();
  expect(calls.length, 1);
});
```

`saveSession` 쪽 1분 규칙은 `end_input_test.dart`에 가짜 저장소로:

```dart
test('1분 미만이면 지운다', () async {
  final repo = FakeRepo();
  await saveSession(repo: repo, row: rowStartedAt(t0), book: book(pages: 280), endedAt: t0.add(const Duration(seconds: 59)));
  expect(repo.calls, ['discard']);
});
test('마지막 페이지면 완독 처리', () async {
  final repo = FakeRepo();
  await saveSession(repo: repo, row: rowStartedAt(t0), book: book(pages: 280), endedAt: t0.add(const Duration(minutes: 30)), endPage: 280);
  expect(repo.calls, ['finish', 'setCurrentPage 280', 'markFinished']);
});
```

- [ ] **Step 2: 실패 확인** — `fvm flutter test test/session/` → FAIL
- [ ] **Step 3: 구현.** 화면 구성은 PROJECT.md "읽기 끝내기" 그대로: 오늘 읽은 시간, "어디까지 읽었나요?" 페이지 칸(`current_page`로 미리 채움, 숫자 키패드, "/ 280쪽 중"), 이번 세션의 소리(마지막 곡 LP, 곡 이름, 환경음 이름), `thumb_up`과 `thumb_down` 아이콘 토글(다시 누르면 해제), "저장" 버튼, "건너뛰기". 저장이나 건너뛰기 후 `SessionController.stop()` 하고 `/`로. 오래된 세션 복구로 들어온 경우 `endedAt`은 Task 9에서 넘긴 `staleEndAt` 값, 아니면 지금(멈춘 상태면 `pausedAt`).
- [ ] **Step 4: 통과 확인** — `fvm flutter test` 전체 → `All tests passed!`, `fvm flutter analyze` → `No issues found!`
- [ ] **Step 5: 실기기 확인.** 세션 2분 → 끝내기 → 페이지 입력, 좋아요 → 저장 → 임시 홈. SQL Editor에서 `select start_page, end_page, liked, paused_ms, ended_at - started_at from reading_sessions order by started_at desc limit 1;`와 `select count(*) from session_tracks where session_id = '<id>';`(1 이상) 확인. 30초짜리 세션은 행이 남지 않는지 확인.
- [ ] **Step 6: 커밋** — `feat(session): 읽기 끝내기 화면과 저장 규칙 추가`

---

## 다음 계획 (이 계획 범위 밖)

- 계획 2: 홈(이어 읽기 카드, 잔디) + 기록(날씨 달력, 세션 카드, 다시 듣기). 임시 홈 삭제, 아래 탭 도입.
- 계획 3: 서재(표지 격자, 탭), 책 상세(사운드트랙 띠, 대표 소리), 바코드 등록, 완독 리뷰, 알라딘에 없는 책 직접 입력.
