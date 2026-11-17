# 화면 공통 기반 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 홈, 기록, 서재와 책 상세, 완독, 직접 입력을 각자 워크트리에서 동시에 만들 수 있도록 탭 틀, 라우트, 세션 복구, 공용 부품, 공용 조회, 다시 듣기 재생기, 환경음 기록을 먼저 만든다.

**Architecture:** go_router `StatefulShellRoute`로 하단 탭 3개를 두고 모든 라우트를 지금 등록한다(화면은 자리표시). 공용 UI는 `lib/core/`, 조회는 기존 `book_repository.dart`와 `session_repository.dart`에 더한다. 다시 듣기는 `SessionAudio`와 분리된 `just_audio` 플레이어 두 개짜리 Riverpod 컨트롤러다.

**Tech Stack:** Flutter (FVM stable), flutter_riverpod 3, go_router 18, just_audio, supabase_flutter.

**Spec:** `docs/superpowers/specs/2026-11-17-screens-design.md` ("공통 결정", "기반"). 서비스 정의는 `docs/PROJECT.md`.

**시작 조건:** `feat/session-sound`가 main에 합쳐진 뒤, main에서 `feat/foundation` 브랜치(Orca 워크트리)로 시작한다. 이 계획이 main에 합쳐져야 화면별 워크트리를 연다.

## Global Constraints

- UI 문구, 주석, 문서, 커밋 메시지에 가운뎃점을 쓰지 않는다.
- 아이콘은 Flutter 기본 `Icons`만. 이모지와 아이콘 패키지 금지. 새 의존성 추가 금지.
- 커밋은 Conventional Commits, 메시지는 한국어, 끝에 `Co-Authored-By` 줄.
- 명령은 `app/`에서 `fvm flutter ...`.
- 읽은 시간 = `ended_at - started_at - paused_ms`. 끝나지 않은 세션(`ended_at is null`)은 집계와 목록에서 뺀다.
- 날짜 기준은 세션 시작 시각의 기기 현지 날짜.
- 시간 표기: 1시간 미만 `42분`, 이상 `1시간 12분`, 정각 `2시간`.
- 다시 듣기는 화면을 벗어나면(탭 이동, 뒤로 가기, 앱 백그라운드) 멈춘다. 세션이 열려 있으면 쓸 수 없다. 동시에 하나만.

## Review Focus

1. **환경음 id가 없거나 지워진 세션**(기존 세션, 음원 삭제): 복구와 다시 듣기가 `ambient_key` 후보로 대신 고른다. 후보도 없으면 환경음 없이 계속. (Task 1 `pickAmbientTrack` 테스트)
2. **다시 듣기 곡이 전부 열리지 않거나 중간에 끊김**: 열리는 다음 곡으로 넘어가고, 더 없으면 멈추고 상태가 비워진다. 멈춘 채 버튼이 "재생 중"으로 남지 않는다. (Task 4 테스트)
3. **다시 듣기 중 세션 시작**: 다시 듣기가 즉시 멈춘다. (Task 4 테스트)
4. **오래된 세션 복구에서 멈춘 채 꺼짐, 추정 끝 시각이 지금보다 늦음**: 끝 시각은 멈춘 시각, 또는 지금으로 잘린다. (Task 5 `decideResume` 테스트)
5. **시간 표기 경계**: 59분 59초는 `59분`, 정확히 60분은 `1시간`, 61분은 `1시간 1분`. (Task 2 테스트)

## 기반이 만드는 이름 (화면 계획이 쓰는 것)

| 이름 | 위치 | 쓰는 화면 |
|---|---|---|
| `formatReadTime(Duration) -> String`, `formatMonthDay(DateTime) -> String` | `lib/core/format.dart` | 전부 |
| `DayPart.label` (`아침` `낮` `저녁` `밤`) | `lib/features/sound/sound_types.dart` | 홈 |
| `BookCover`, `LpDisc`, `ReasonIcons`, `Yes24Credit` | `lib/core/widgets/` | 전부 |
| `MyBook.addedAt`, `MyBook.lastReadAt`, `myBooks()` | `book_repository.dart` | 홈, 서재, 책 상세 |
| `sortReading(Iterable<MyBook>) -> List<MyBook>` | `book_repository.dart` | 홈, 서재 |
| `PastSession`, `SessionRepository.endedSessions(...)` | `session_repository.dart` | 홈, 기록, 책 상세 |
| `replayProvider`, `ReplayButton` | `lib/features/sound/replay.dart`, `lib/core/widgets/replay_button.dart` | 기록, 책 상세 |
| 라우트 `/`, `/library`, `/records`, `/book/:isbn`, 자리표시 화면 | `lib/router.dart`, 각 기능 폴더 | 전부 |

---

### Task 1: 환경음 기록

**Files:**
- Modify: `app/lib/features/sound/matching.dart`
- Modify: `app/lib/features/session/session_repository.dart` (`SessionRow`, `_cols`, `createSession`)
- Modify: `app/lib/features/session/session_controller.dart` (`_begin`, `_restore`, `_play`)
- Test: `app/test/sound/matching_test.dart`, `app/test/session/session_controller_test.dart`

**Interfaces:**
- Produces: `Track? pickAmbientTrack(List<Track> catalog, {required String key, String? id, required Random rng})`. `SessionRow.ambientId` (`String?`). `createSession(..., required String? ambientId)`.

- [x] **Step 1: 실패하는 테스트 작성** (`matching_test.dart`)

```dart
group('pickAmbientTrack', () {
  final rain1 = Track(id: 'r1', kind: 'ambient', title: '빗소리 1', url: 'u', moods: ['rain']);
  final rain2 = Track(id: 'r2', kind: 'ambient', title: '빗소리 2', url: 'u', moods: ['rain']);
  final song = Track(id: 'm', kind: 'music', title: '곡', url: 'u', moods: ['rain']);
  final all = [rain1, rain2, song];

  test('id가 목록에 있으면 그 음원', () {
    expect(pickAmbientTrack(all, key: 'rain', id: 'r2', rng: Random(0)), rain2);
  });
  test('id가 없거나 지워졌으면 key의 ambient 후보 중 하나', () {
    for (final id in [null, 'gone']) {
      expect([rain1, rain2], contains(pickAmbientTrack(all, key: 'rain', id: id, rng: Random(0))));
    }
  });
  test('music은 후보가 아니다, 후보가 없으면 null', () {
    expect(pickAmbientTrack([song], key: 'rain', id: null, rng: Random(0)), isNull);
  });
});
```

`session_controller_test.dart`: 기존 `FakeRepo.createSession`에 `required String? ambientId`를 더하고, 테스트 두 개를 추가한다.
- `begin은 고른 환경음 id를 createSession에 넘긴다`: `openSession`이 null인 가짜 저장소, catalog에 6개 key마다 ambient 하나. 기록된 `ambientId`의 음원 제목이 `state.ambientTitle`과 같은지 확인. 테스트 환경에서 `currentWeather()`가 위치 권한 때문에 끝나지 않으면 이 테스트는 빼고 아래 restore 테스트만 둔다.
- `restore는 row.ambientId의 음원을 쓴다`: `openRow`에 `ambientId: 'r2'`, catalog에 `r1`, `r2`(둘 다 `rain`) → `state.ambientTitle == '빗소리 2'`.

- [x] **Step 2: 실패 확인**

Run: `fvm flutter test test/sound/matching_test.dart test/session/session_controller_test.dart`
Expected: FAIL (`pickAmbientTrack` 없음, `ambientId` 파라미터 없음)

- [x] **Step 3: 구현**

- `pickAmbientTrack`: `kind == 'ambient'` 중 `id`가 일치하면 그것, 아니면 `moods.contains(key)`인 것 중 무작위, 없으면 null.
- `SessionRow`에 `ambientId` 필드(`copyWith`, `fromRow`의 `r['ambient_id']`), `_cols`에 `ambient_id` 추가. `createSession`이 `'ambient_id': ambientId`를 넣는다.
- 컨트롤러: `_begin`은 `pickAmbient`로 key를 고른 뒤 `pickAmbientTrack(catalog, key: ambientKey, rng: _rng)`로 음원을 정해 `ambientId: ambient?.id`로 세션을 만든다. `_restore`는 `pickAmbientTrack(catalog, key: row.ambientKey, id: row.ambientId, rng: _rng)`. `_play(row, book, catalog, ambient)`는 음원을 인자로 받고 직접 고르지 않는다.

- [x] **Step 4: 통과 확인**

Run: `fvm flutter analyze && fvm flutter test`
Expected: No issues found, All tests passed

- [x] **Step 5: 커밋**

```bash
git add app/lib/features/sound/matching.dart app/lib/features/session app/test
git commit -m "feat(session): 세션에서 실제로 튼 환경음을 기록하고 복구에 사용"
```

---

### Task 2: 공용 표기와 부품

**Files:**
- Create: `app/lib/core/format.dart`
- Create: `app/lib/core/widgets/book_cover.dart`, `reason_icons.dart`, `yes24_credit.dart`
- Move: `app/lib/features/session/lp_disc.dart` → `app/lib/core/widgets/lp_disc.dart` (`git mv`, 내용 그대로)
- Modify: `app/lib/features/sound/sound_types.dart` (`DayPart.label`)
- Modify: `app/lib/features/session/session_screen.dart` (`_Cover`, `_ReasonChip` 삭제 후 공용 부품 사용), `end_screen.dart` (시간 표기, LP import)
- Test: `app/test/core/format_test.dart`, `app/test/core/widgets_test.dart`, import 경로 수정 `app/test/session/session_screen_test.dart`

**Interfaces:**
- Produces:
  - `String formatReadTime(Duration d)`: 분 단위 내림
  - `String formatMonthDay(DateTime d)`: `11월 17일`
  - `DayPart.label`: `아침` `낮` `저녁` `밤`
  - `BookCover({required String? url, double width = 130})`: 2:3 비율, url이 null이거나 로드 실패면 `surfaceContainerHighest` 바탕에 `Icons.menu_book`. 세션 화면의 그림자와 모서리 그대로.
  - `ReasonIcons({required Genre? genre, required Weather? weather, required DayPart dayPart})`: 세션 화면 `_ReasonChip`의 모양. null 아이콘은 뺀다.
  - `Yes24Credit()`: `도서 정보 제공: 예스24`, `bodySmall`, 가운데 정렬
  - `LpDisc`: 기존 그대로, 경로만 `core/widgets/lp_disc.dart`

- [x] **Step 1: 실패하는 테스트 작성**

```dart
// format_test.dart
test('formatReadTime 경계', () {
  expect(formatReadTime(const Duration(minutes: 42)), '42분');
  expect(formatReadTime(const Duration(minutes: 59, seconds: 59)), '59분');
  expect(formatReadTime(const Duration(minutes: 60)), '1시간');
  expect(formatReadTime(const Duration(minutes: 61)), '1시간 1분');
  expect(formatReadTime(const Duration(hours: 2)), '2시간');
  expect(formatReadTime(const Duration(minutes: 72)), '1시간 12분');
});
test('formatMonthDay', () => expect(formatMonthDay(DateTime(2026, 11, 7)), '11월 7일'));

// widgets_test.dart
testWidgets('BookCover는 url이 없으면 책 아이콘', (t) async {
  await t.pumpWidget(const MaterialApp(home: BookCover(url: null)));
  expect(find.byIcon(Icons.menu_book), findsOneWidget);
});
testWidgets('ReasonIcons는 날씨가 없으면 아이콘 두 개', (t) async {
  await t.pumpWidget(const MaterialApp(
    home: ReasonIcons(genre: Genre.poetry, weather: null, dayPart: DayPart.night)));
  expect(find.byType(Icon), findsNWidgets(2));
});
```

- [x] **Step 2: 실패 확인**

Run: `fvm flutter test test/core`
Expected: FAIL (파일 없음)

- [x] **Step 3: 구현하고 세션 화면과 끝내기 화면을 공용 부품으로 바꾼다**

끝내기 화면의 `'${minutes ~/ 60}시간 ${minutes % 60}분'`은 `formatReadTime`으로 바꾼다(정각이 `2시간 0분`으로 나오던 것이 고쳐진다). 세션 화면의 큰 타이머(`_hms`)는 그대로 둔다.

- [x] **Step 4: 통과 확인**

Run: `fvm flutter analyze && fvm flutter test`
Expected: No issues found, All tests passed

- [x] **Step 5: 커밋**

```bash
git add app/lib app/test
git commit -m "refactor(core): 표지, LP, 이유 아이콘, 시간 표기를 공용 부품으로 분리"
```

---

### Task 3: 공용 조회

**Files:**
- Modify: `app/lib/features/library/book_repository.dart`
- Modify: `app/lib/features/session/session_repository.dart`
- Test: `app/test/library/book_repository_test.dart`, `app/test/session/past_session_test.dart`

**Interfaces:**
- Produces:
  - `MyBook`에 `DateTime addedAt`(`user_books.created_at`), `DateTime? lastReadAt`(그 책의 끝난 세션 중 가장 늦은 `ended_at`). `myBookColumns`에 `created_at` 추가.
  - `Future<List<MyBook>> myBooks()`: 읽는 중과 완독 전부, 정렬 없음(화면이 정렬). `user_books` 조회 한 번과 `reading_sessions.select('isbn, ended_at').not('ended_at', 'is', null)` 한 번을 받아 `withLastRead`로 합친다.
  - `List<MyBook> withLastRead(List<MyBook> books, List<({String isbn, DateTime endedAt})> ended)`: 순수 함수
  - `List<MyBook> sortReading(Iterable<MyBook> books)`: 순수 함수. `finishedAt == null`인 책만, `lastReadAt` 최근 순, `lastReadAt`이 null인 책은 그 뒤에 `addedAt` 최근 순. 테스트(`book_repository_test.dart`): 읽은 책 둘(11/1, 11/5), 안 읽은 책 둘(addedAt 다름), 완독 책 하나 → 순서 [11/5, 11/1, 최근 추가, 오래전 추가], 완독 책 제외.
  - `myReadingBooks()`는 Task 5에서 임시 홈과 함께 지운다.
  - `class PastSession { String id, isbn; DateTime startedAt, endedAt; int pausedMs; int? startPage, endPage; Mood mood; Weather? weather; DayPart dayPart; bool? liked; String ambientKey; String? ambientId; int trackCount; Duration get readTime; }` 와 `PastSession.fromRow(Map)`. 시각은 `toLocal()`로 바꿔 둔다.
  - `SessionRepository.endedSessions({DateTime? from, DateTime? to, String? isbn}) -> Future<List<PastSession>>`: `ended_at` not null, `started_at >= from`, `started_at < to`, `isbn` 일치, `started_at` 오름차순. 선택 열에 `session_tracks(count)`를 넣어 `trackCount`를 채운다.
  - `SessionRepository.replayOf(PastSession s) -> Future<({List<Track> music, Track? ambient})>`: `session_tracks`를 `position` 순으로 `tracks(...)`와 함께 읽어 `track_id`가 null인 행을 빼고, 환경음은 `catalog()`와 `pickAmbientTrack(catalog, key: s.ambientKey, id: s.ambientId, rng: Random())`.

- [x] **Step 1: 실패하는 테스트 작성**

```dart
// past_session_test.dart
test('fromRow와 readTime', () {
  final s = PastSession.fromRow({
    'id': 's', 'isbn': 'A',
    'started_at': '2026-11-17T10:00:00Z', 'ended_at': '2026-11-17T11:30:00Z',
    'paused_ms': 600000, 'start_page': 120, 'end_page': null,
    'moods': ['calm'], 'weather': null, 'time_of_day': 'night',
    'liked': true, 'ambient_key': 'rain', 'ambient_id': null,
    'session_tracks': [{'count': 3}],
  });
  expect(s.readTime, const Duration(minutes: 80));
  expect(s.weather, isNull);
  expect(s.trackCount, 3);
  expect(s.startedAt.isUtc, isFalse);
});

// book_repository_test.dart
test('withLastRead는 책마다 가장 늦은 종료 시각', () {
  final a = MyBook(isbn: 'A', title: 'a', addedAt: DateTime(2026));
  final b = MyBook(isbn: 'B', title: 'b', addedAt: DateTime(2026));
  final r = withLastRead([a, b], [
    (isbn: 'A', endedAt: DateTime(2026, 11, 1)),
    (isbn: 'A', endedAt: DateTime(2026, 11, 5)),
  ]);
  expect(r[0].lastReadAt, DateTime(2026, 11, 5));
  expect(r[1].lastReadAt, isNull);
});
```

- [x] **Step 2: 실패 확인**

Run: `fvm flutter test test/library/book_repository_test.dart test/session/past_session_test.dart`
Expected: FAIL

- [x] **Step 3: 구현**

`MyBook` 생성자에 `addedAt`이 필수로 늘어나므로 테스트의 `MyBook(...)` 호출을 함께 고친다.

- [x] **Step 4: 통과 확인**

Run: `fvm flutter analyze && fvm flutter test`
Expected: No issues found, All tests passed

- [x] **Step 5: 커밋**

```bash
git add app/lib app/test
git commit -m "feat(library): 화면 공용 책 목록과 끝난 세션 조회 추가"
```

---

### Task 4: 다시 듣기 재생기

**Files:**
- Create: `app/lib/features/sound/replay.dart`
- Create: `app/lib/core/widgets/replay_button.dart`
- Create: `app/test/fakes.dart` (`test/sound/session_audio_test.dart`의 `FakePlayer`를 옮기고 두 테스트가 같이 쓴다)
- Test: `app/test/sound/replay_test.dart`

**Interfaces:**
- Consumes: `Player`, `JustAudioPlayer` (`session_audio.dart`), `PastSession`, `SessionRepository.replayOf` (Task 3), `sessionControllerProvider`
- Produces:
  - `class ReplayState { String sessionId; Track? track; }`
  - `final replayProvider = NotifierProvider<ReplayController, ReplayState?>(...)`
  - `final replayPlayersProvider = Provider<({Player music, Player ambient})>`: 기본은 `JustAudioPlayer` 두 개, 테스트에서 override
  - `ReplayController.toggle(PastSession s) -> Future<void>`: 같은 세션이 재생 중이면 멈춤, 아니면 앞의 것을 멈추고 `replayOf`로 받아 재생. 세션이 열려 있으면(`sessionControllerProvider != null`) 아무것도 하지 않는다.
  - `ReplayController.stop() -> Future<void>`: 두 플레이어 정지, state null
  - `ReplayButton({required PastSession session})`: `trackCount == 0`이면 `SizedBox.shrink()`. 재생 중이면 `Icons.stop`, 아니면 `Icons.play_arrow`. 세션이 열려 있으면 비활성. 앱이 `paused` 또는 `hidden` 상태가 되거나 버튼이 dispose되면 그 세션이 재생 중일 때 `stop()`.
  - `replayOf`는 `sessionRepositoryProvider`로 부른다(테스트에서 가짜 저장소로 override).

동작: 곡은 목록 순서로 한 번씩. `completed` 또는 스트림 오류면 다음 곡, `setUrl` 실패면 그다음 곡을 시도한다. 더 없으면 `stop()`. 환경음은 `LoopMode.one`, 음량 0.35(세션과 같게), 로드 실패면 환경음 없이 계속. `ref.listen(sessionControllerProvider, ...)`로 세션이 생기면 `stop()`. 셔플과 반복은 없다.

- [x] **Step 1: 실패하는 테스트 작성** (`replay_test.dart`, `ProviderContainer`에 가짜 플레이어와 `replayOf`가 정해진 목록을 주는 가짜 저장소를 override)

```dart
test('곡을 순서대로 틀고 마지막 곡이 끝나면 멈춘다', () async {
  await c.read(replayProvider.notifier).toggle(session('s1'));
  expect(c.read(replayProvider)?.track?.id, 'a');
  music.complete(); await pumpEventQueue();
  expect(c.read(replayProvider)?.track?.id, 'b');
  music.complete(); await pumpEventQueue();
  expect(c.read(replayProvider), isNull);
  expect(ambient.playing, isFalse);
});
test('열리지 않는 곡은 건너뛰고, 전부 실패하면 멈춘다', () async {
  // music = FakePlayer(failUrls: {'ua', 'ub'})
  await c.read(replayProvider.notifier).toggle(session('s1'));
  expect(c.read(replayProvider), isNull);
});
test('같은 세션을 다시 누르면 멈추고, 다른 세션을 누르면 바꿔 튼다', () async { ... });
test('세션이 열려 있으면 재생하지 않는다', () async { ... });
test('재생 중에 세션이 시작되면 멈춘다', () async {
  // sessionControllerProvider를 SessionState를 돌려주는 가짜 Notifier로 바꿔 state를 null에서 값으로 바꾼다
  expect(c.read(replayProvider), isNull);
});
```

`ReplayButton` 위젯 테스트: `trackCount: 0`이면 `Icons.play_arrow` 없음.

- [x] **Step 2: 실패 확인**

Run: `fvm flutter test test/sound`
Expected: FAIL (`replay.dart` 없음)

- [x] **Step 3: 구현**

- [x] **Step 4: 통과 확인**

Run: `fvm flutter analyze && fvm flutter test`
Expected: No issues found, All tests passed

- [x] **Step 5: 커밋**

```bash
git add app/lib app/test
git commit -m "feat(sound): 지난 세션 소리를 다시 듣는 재생기 추가"
```

---

### Task 5: 탭 틀, 라우트, 세션 복구 이전

**Files:**
- Create: `app/lib/shell.dart` (`AppShell`)
- Create: `app/lib/features/session/resume.dart`
- Create: `app/lib/features/home/home_screen.dart` (`temp_home_screen.dart`를 `git mv` 후 복구 로직 제거)
- Create: `app/lib/features/library/library_screen.dart`, `app/lib/features/library/book_screen.dart`, `app/lib/features/records/records_screen.dart` (자리표시)
- Modify: `app/lib/router.dart`, `app/lib/features/library/book_repository.dart` (`myReadingBooks` 삭제)
- Test: `app/test/session/resume_test.dart`

**Interfaces:**
- Consumes: `staleAfter`, `staleEndAt` (`session_clock.dart`), `SessionRepository.openSession`, `lastPlayedAt`, `myBook`, `myBooks`, `replayProvider`
- Produces:
  - `sealed class ResumeAction`, `ResumeSession()`, `EndStale(DateTime endedAt)`
  - `ResumeAction decideResume({required SessionRow row, required DateTime now, DateTime? lastPlayedAt})`
  - `AppShell({required StatefulNavigationShell shell})`: `NavigationBar` 3개(홈 `Icons.home`, 서재 `Icons.menu_book`, 기록 `Icons.calendar_month`). 탭을 바꿀 때 `replayProvider.notifier.stop()`. `initState`에서 복구를 한 번 실행한다(지금 `TempHomeScreen._resumeOpenSession`과 같은 흐름, 판단은 `decideResume`, 예외는 무시).
  - 라우트: `StatefulShellRoute.indexedStack` 가지 `/` → `HomeScreen`, `/library` → `LibraryScreen`, `/records` → `RecordsScreen`. 탭 밖: `/add`, `/session/end`, `/session/:isbn`, `/book/:isbn` → `BookScreen(isbn:)`. 순서 주석(`/session/end`가 먼저)은 유지.
  - `HomeScreen`: 임시 홈의 책 목록을 그대로 두되 `myBooks()`에서 `finishedAt == null`만, 로그아웃은 AppBar 오른쪽. `LibraryScreen`, `RecordsScreen`, `BookScreen`은 `Center(Text('서재'))`처럼 이름만 보이는 자리표시. 화면 워크트리가 이 파일들을 채운다.

- [x] **Step 1: 실패하는 테스트 작성** (`resume_test.dart`)

```dart
final now = DateTime(2026, 11, 17, 12);
SessionRow row(Duration ago, {DateTime? pausedAt}) => SessionRow(
  id: 's', isbn: 'A', startedAt: now.subtract(ago),
  mood: Mood.calm, dayPart: DayPart.day, ambientKey: 'rain', pausedAt: pausedAt);

test('12시간 이내는 이어 간다', () {
  expect(decideResume(row: row(const Duration(hours: 11)), now: now), isA<ResumeSession>());
});
test('오래된 세션은 마지막 곡 + 10분에 끝낸다', () {
  final last = now.subtract(const Duration(hours: 10));
  final a = decideResume(row: row(const Duration(hours: 13)), now: now, lastPlayedAt: last);
  expect((a as EndStale).endedAt, last.add(const Duration(minutes: 10)));
});
test('멈춘 채 꺼졌으면 멈춘 시각', () {
  final p = now.subtract(const Duration(hours: 12, minutes: 30));
  final a = decideResume(row: row(const Duration(hours: 13), pausedAt: p), now: now);
  expect((a as EndStale).endedAt, p);
});
test('추정이 지금보다 늦으면 지금', () {
  final a = decideResume(row: row(const Duration(hours: 13)), now: now,
      lastPlayedAt: now.subtract(const Duration(minutes: 1)));
  expect((a as EndStale).endedAt, now);
});
```

- [x] **Step 2: 실패 확인**

Run: `fvm flutter test test/session/resume_test.dart`
Expected: FAIL

- [x] **Step 3: 구현** (`decideResume`, `AppShell`, 라우터, 화면 파일 이동과 자리표시, `myReadingBooks` 삭제)

- [x] **Step 4: 통과 확인**

Run: `fvm flutter analyze && fvm flutter test`
Expected: No issues found, All tests passed

- [ ] **Step 5: 기기에서 확인** (건너뜀: 기반 워크트리에 .env와 기기가 없음)

Run: `fvm flutter run --dart-define-from-file=.env` (Android)
Expected: 하단 탭 3개가 보이고 탭을 오가도 각 탭이 유지된다. 홈의 책을 눌러 세션을 시작하고 앱을 강제 종료한 뒤 다시 열면 세션 화면으로 돌아온다. 서재와 기록 탭에서 앱을 열어도 같다.

- [x] **Step 6: 커밋**

```bash
git add app/lib app/test
git commit -m "feat(app): 하단 탭과 화면 라우트를 만들고 세션 복구를 탭 틀로 이전"
```
