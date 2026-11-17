# 책 직접 입력과 바코드 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** YES24에 없는 책을 제목, 저자, 전체 페이지로 직접 등록하고, 책 추가 화면에 ISBN 바코드 스캔을 더한다.

**Architecture:** 직접 입력한 책은 `books`에 `manual-<uuid>` 키와 `owner_id`로 저장하고, 읽기 정책으로 본인에게만 보이게 한다. 저장은 `book` Edge Function(service role)이 하므로 앱은 `books`에 쓰지 않는다. 바코드는 이미 의존성에 있는 `mobile_scanner`로 ISBN을 읽어 기존 `book` 함수의 ISBN 조회를 쓴다.

**Tech Stack:** Flutter (FVM stable), mobile_scanner, supabase_flutter, Supabase Edge Functions (Deno, TypeScript), Postgres.

**Spec:** `docs/superpowers/specs/2026-11-17-screens-design.md` ("직접 입력"). `docs/PROJECT.md` "책 추가"(바코드 스캔 또는 제목 검색).

**시작 조건:** 기반이 main에 합쳐진 뒤 main에서 `feat/manual-book`.

## Global Constraints

- 가운뎃점 금지. 아이콘은 Flutter 기본 `Icons`만. 새 의존성 금지.
- 커밋은 한국어 Conventional Commits, 끝에 `Co-Authored-By` 줄. 앱 명령은 `app/`에서 `fvm flutter ...`, Edge Function 테스트는 `deno test supabase/functions/`.
- 이 워크트리가 고치는 파일: `supabase/migrations/`(새 파일 하나), `supabase/functions/book/`, `app/lib/features/library/add_book_screen.dart`, 새 파일 `app/lib/features/library/manual_book_screen.dart`, `scan_screen.dart`, `book_repository.dart`(파일 끝에 함수 추가만), 해당 테스트.
- **원격에 배포하지 않는다**(`supabase db push`, `supabase functions deploy` 금지). 배포는 사람이 확인한 뒤 따로 한다.

## Review Focus

1. **제목이 공백뿐, 페이지가 0이나 문자**: 앱에서 저장 버튼 비활성 / 페이지 오류 문구. 함수도 400을 돌려준다. (Task 1, Task 2 테스트)
2. **바코드가 ISBN13이 아님(ISBN10, 다른 상품 바코드)**: 무시하고 계속 스캔. (Task 3 테스트 `isbnFromBarcode`)
3. **스캔한 ISBN이 YES24에 없음**: `YES24에 없는 책이에요` 안내와 `직접 입력` 버튼. (Task 3 위젯 테스트)
4. **다른 사용자가 직접 입력한 책**: `books`에서 보이지 않는다. 정책 SQL이 `owner_id is null or owner_id = auth.uid()`인지 Task 1 리뷰에서 확인.
5. **검색 결과가 0개**: 결과 대신 `찾는 책이 없나요? 직접 입력`만 보인다. (Task 2 위젯 테스트)

---

### Task 1: DB와 Edge Function

**Files:**
- Create: `supabase/migrations/20261117000000_manual_books.sql`
- Create: `supabase/functions/book/manual.ts`, `supabase/functions/book/manual_test.ts`
- Modify: `supabase/functions/book/index.ts`

**Interfaces:**
- Produces:
  - 마이그레이션: `alter table public.books add column owner_id uuid references auth.users on delete cascade;` 정책 `"books readable"`을 지우고 같은 이름으로 `for select to authenticated using (owner_id is null or owner_id = (select auth.uid()))`.
  - `parseManual(body: unknown): { title: string; author: string | null; pages: number | null } | null` (`manual.ts`): `title`은 trim 후 1~200자, `author`는 trim 후 비면 null(최대 100자), `pages`는 없거나 null이면 null, 있으면 1 이상 정수. 어기면 null.
  - 함수 요청 `POST {manual: {title, author?, pages?}}` → `books`에 `{isbn: "manual-" + crypto.randomUUID(), title, author, pages, owner_id: <요청 사용자 id>}` insert, 200으로 그 행. `parseManual`이 null이면 400 `{error: "bad manual"}`. `requireUser`가 돌려준 사용자 id를 쓴다.

- [ ] **Step 1: 실패하는 테스트 작성** (`manual_test.ts`)

```ts
Deno.test("parseManual: 정상", () => {
  assertEquals(parseManual({ title: " 책 ", author: " ", pages: 320 }), { title: "책", author: null, pages: 320 });
});
Deno.test("parseManual: 제목 공백, 페이지 0이나 소수나 문자열은 null", () => {
  for (const b of [{ title: "  " }, { title: "a", pages: 0 }, { title: "a", pages: 1.5 }, { title: "a", pages: "3" }, null, "x"]) {
    assertEquals(parseManual(b), null);
  }
});
Deno.test("parseManual: 201자 제목은 null", () => assertEquals(parseManual({ title: "a".repeat(201) }), null));
```

- [ ] **Step 2: 실패 확인** — Run: `deno test supabase/functions/book/` / Expected: FAIL (모듈 없음)
- [ ] **Step 3: 구현** (`index.ts`에서 `body.manual`이 있으면 처리, 기존 `q`, `isbn` 분기 앞에)
- [ ] **Step 4: 통과 확인** — Run: `deno test supabase/functions/` / Expected: ok
- [ ] **Step 5: 커밋** — `feat(book): 직접 입력한 책 저장과 본인만 읽는 정책 추가`

---

### Task 2: 직접 입력 화면

**Files:**
- Modify: `app/lib/features/library/book_repository.dart` (파일 끝에 `addManualBook`)
- Create: `app/lib/features/library/manual_book_screen.dart`
- Modify: `app/lib/features/library/add_book_screen.dart`
- Test: `app/test/library/manual_book_screen_test.dart`, `app/test/library/add_book_screen_test.dart`

**Interfaces:**
- Produces:
  - `Future<String> addManualBook({required String title, String? author, int? pages, required Genre genre})`: 함수 호출로 `books` 행을 만들고 그 `isbn`으로 `user_books`를 만든 뒤 `isbn`을 돌려준다.
  - `ManualBookScreen({String? initialTitle, required Future<void> Function({required String title, String? author, int? pages, required Genre genre}) add})`: 입력 칸 `제목`, `저자 (선택)`, `전체 페이지 (선택)`(숫자 키보드, `digitsOnly`). 제목이 trim 후 비면 `다음` 비활성. 페이지가 0이면 칸 아래 `1 이상으로 적어 주세요`, `다음` 비활성. `다음` → 기존 장르 시트(`어떤 분위기의 책인가요?`)와 같은 시트 → `add` → 화면 두 개(직접 입력, 책 추가)를 닫고 원래 화면으로.
  - 장르 시트는 `add_book_screen.dart`의 `_askGenre`를 `Future<Genre?> askGenre(BuildContext context)` 최상위 함수로 꺼내 두 화면이 같이 쓴다.
  - `AddBookScreen`에 `addManual` 인자(기본 `addManualBook`). 검색을 한 번이라도 했으면 결과 목록 맨 아래(0개면 결과 자리)에 `찾는 책이 없나요? 직접 입력` `TextButton` → `ManualBookScreen(initialTitle: 마지막 검색어)`.

- [ ] **Step 1: 실패하는 위젯 테스트 작성**

```dart
testWidgets('제목이 비면 다음 비활성, 페이지 0이면 안내', ...);
testWidgets('입력 후 장르를 고르면 add가 trim된 값으로 불린다', ... expect(args, (title: '책', author: null, pages: 320, genre: Genre.poetry)));
testWidgets('검색 결과가 0개면 직접 입력 버튼만', ...);
testWidgets('검색 전에는 직접 입력 버튼이 없다', ...);
```

- [ ] **Step 2: 실패 확인** — Run: `fvm flutter test test/library` / Expected: FAIL
- [ ] **Step 3: 구현**
- [ ] **Step 4: 통과 확인** — Run: `fvm flutter analyze && fvm flutter test` / Expected: No issues found, All tests passed
- [ ] **Step 5: 커밋** — `feat(library): YES24에 없는 책 직접 입력 화면 추가`

---

### Task 3: 바코드 스캔

**Files:**
- Create: `app/lib/features/library/scan_screen.dart`
- Modify: `app/lib/features/library/book_repository.dart` (파일 끝에 `lookupIsbn`), `add_book_screen.dart`
- Test: `app/test/library/scan_test.dart`, `app/test/library/add_book_screen_test.dart`

**Interfaces:**
- Produces:
  - `String? isbnFromBarcode(String? raw)`: 숫자 13자리이고 `978` 또는 `979`로 시작하며 체크 숫자가 맞으면 그 값, 아니면 null
  - `Future<BookHit?> lookupIsbn(String isbn)`: `book` 함수 `{isbn}` 호출. 404(`FunctionException.status == 404`)면 null, 그 밖의 오류는 던진다. 이 호출은 `books`에 행을 만든다(기존 동작).
  - `ScanScreen()`: `MobileScanner` 전체 화면, 처음 유효한 ISBN에서 그 값을 `Navigator.pop`. 카메라 권한 거부나 오류면 `카메라를 쓸 수 없어요` 문구와 닫기.
  - `AddBookScreen`에 `lookup` 인자(기본 `lookupIsbn`)와 검색창 오른쪽 `IconButton(Icons.qr_code_scanner)`. 스캔 결과로 `lookup` → 찾으면 기존 `_pick`(장르 시트 후 등록), 없으면 `YES24에 없는 책이에요` 다이얼로그에 `직접 입력`(→ `ManualBookScreen`)과 `닫기`.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
test('isbnFromBarcode', () {
  expect(isbnFromBarcode('9788936434120'), '9788936434120');
  expect(isbnFromBarcode('9788936434121'), isNull); // 체크 숫자 틀림
  expect(isbnFromBarcode('8936434121'), isNull);    // ISBN10
  expect(isbnFromBarcode('8801234567893'), isNull); // 978/979 아님
  expect(isbnFromBarcode(null), isNull);
});
testWidgets('스캔한 책이 YES24에 없으면 안내와 직접 입력', ...); // scan을 주입: AddBookScreen(scan: () async => '9788936434120', lookup: (_) async => null)
```

`AddBookScreen`에 `Future<String?> Function(BuildContext)? scan` 인자를 두어(기본은 `ScanScreen`을 push) 테스트가 카메라 없이 돌게 한다.

- [ ] **Step 2: 실패 확인** — Run: `fvm flutter test test/library` / Expected: FAIL
- [ ] **Step 3: 구현**
- [ ] **Step 4: 통과 확인** — Run: `fvm flutter analyze && fvm flutter test` / Expected: No issues found, All tests passed
- [ ] **Step 5: 커밋** — `feat(library): ISBN 바코드 스캔으로 책 추가`
