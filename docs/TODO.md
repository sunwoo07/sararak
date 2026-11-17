# 할 일

끝난 항목은 지운다.

## 1. 실기기 확인

모든 화면이 테스트만 통과했고 기기에서 돌려 보지 않았다. Android에서 `cd app && fvm install && fvm flutter run --dart-define-from-file=.env`. 라우터를 바꾼 뒤에는 핫 리로드(`r`)가 아니라 다시 실행하거나 `R`.

- 하단 탭이 서재, 홈, 기록 순이고 누른 탭의 화면이 나온다. 탭을 오가도 스크롤과 선택이 유지된다
- 홈: 로고 머리줄, 최근 3개월 잔디가 가로를 꽉 채운다(360dp에서 칸이 약 8px, 읽히는지), 이어 읽기 카드
- 세션: 홈으로 내리기(⌄)나 뒤로 가기 후 홈 아래 미니 플레이어(LP, 곡, 책)가 낮은 막대로 보이고, 누르면 세션으로 돌아온다. 타이머와 음악은 끊기지 않는다
- 세션 중 앱을 강제 종료하고 다시 열면 세션 화면으로 돌아온다
- 세션 끝내기 → 홈의 이어 읽기와 잔디가 갱신된다. 마지막 페이지를 입력하면 "다 읽었어요" 단계
- 책 추가: 바코드 스캔, YES24에 없는 책 직접 입력
- 책 상세: 처음 읽기와 이어 읽기 구분, YES24 링크, 장르 변경, 책 삭제, 완독 처리와 별점 수정
- 다시 듣기 ▶(기록, 책 상세). 다른 탭으로 가거나 앱을 내리면 멈춘다
- 버튼 효과음: 크기가 적당하고, 세션 음악과 다시 듣기가 끊기지 않고, 무음 모드에서 안 난다. 세션 화면에서는 안 난다
- 새 테마(라이트, 다크), 앱 아이콘, 홈 화면의 앱 이름 "사라락"
- 시스템 글꼴을 가장 크게 해도 서재 격자, 홈 카드, 잔디가 넘치지 않는다

## 2. 음원 채우기

원격 DB 기준(2026-11-17) 연주곡 15곡(목표 70, 무드마다 7), 환경음 0개, 앨범 커버 0개. 환경음이 없어서 지금은 어떤 세션에서도 환경음이 나오지 않는다.

- 환경음: `docs/tracks/ambient-candidates.md`의 CC0 후보(키마다 3개, ★ 추천)를 듣고 골라 Freesound에서 받아 같은 문서 끝 순서대로 등록. 키 6개(`rain` `fireplace` `wind` `cafe` `birds` `crickets`) 모두 최소 하나.
- 연주곡: 2곡뿐인 무드(bright, dark, dreamy, epic, focus, tense, wonder)부터 무드마다 3곡 이상. 곡 고르는 기준은 `docs/PROJECT.md` "음원".

## 3. 디자인 정리

- `docs/design/DESIGN.md` 끝 "고칠 곳": 화면 파일에 남은 하드코딩 색과 크기를 명세 값으로.
- 하단 탭(NavigationBar)과 서재 상단 탭(TabBar)은 테마로 Android 기본 클릭음을 끌 수 없어, 시스템 터치음을 켠 기기에서 효과음과 겹친다. 위젯에서 막을지 실기기에서 듣고 정한다.

## 4. 알려진 한계 (급하지 않음)

- 바코드로 찾은 책은 `book` 함수를 두 번 부른다(조회, 등록).
- 직접 입력에서 `user_books` 저장이 실패한 뒤 다시 시도하면 본인만 보이는 빈 `books` 행이 남을 수 있다.
- 앱을 켠 채 자정을 넘기면 홈과 기록의 오늘 표시가 바로 바뀌지 않는다.
- `app/lib/shell.dart`의 `ref.exists`는 폐기 경고를 무시해 둔 상태. riverpod이 `provider.exist`를 공개하면 바꾼다.
- Orca가 남긴 잠긴 워크트리 `/Users/sunwoo/orca/workspaces/.orca-preparing/…`(예전 main). Orca에서 안 보이면 `git worktree remove --force`.

## 5. 소셜 로그인 provider 등록

앱 코드는 준비되어 있다(`app/lib/features/auth/login_screen.dart`). 대시보드에 키를 넣으면 동작한다.

세 provider 모두 콜백 주소는 같다.

```
https://chxtjflhcprcktaixzmy.supabase.co/auth/v1/callback
```

client secret은 대시보드에만 입력하고 저장소에는 커밋하지 않는다.

### Google

1. Google Cloud Console → API 및 서비스 → OAuth 동의 화면 설정 (앱 이름, 지원 이메일, 범위 `email`, `profile`)
2. 사용자 인증 정보 → OAuth 클라이언트 ID 만들기 → 유형 **웹 애플리케이션**, 승인된 리디렉션 URI에 위 콜백 주소
3. Supabase 대시보드 → Authentication → Sign In / Providers → Google: Client ID, Client Secret 입력 후 활성화

### 카카오

1. Kakao Developers → 내 애플리케이션 → 앱 추가
2. 카카오 로그인 활성화, Redirect URI에 위 콜백 주소
3. 보안 → Client Secret 발급 후 **활성화**
4. 동의항목: 닉네임, 프로필 사진, 카카오계정(이메일)
   - Supabase는 기본적으로 이메일을 요구한다. 이메일 동의항목을 쓰려면 비즈 앱 전환이 필요할 수 있다.
   - 비즈 앱 전환이 어려우면 Kakao provider 설정에서 "Allow users without an email"을 켠다.
5. Supabase 대시보드 → Kakao: REST API 키(Client ID), Client Secret 입력 후 활성화

### 네이버

Supabase 기본 provider가 아니므로 custom provider로 등록한다.

1. 네이버 개발자센터 → 애플리케이션 등록 → 사용 API **네이버 로그인**, 제공 정보 이메일, 별명, 프로필 사진
2. 서비스 URL과 Callback URL에 위 콜백 주소
3. Supabase 대시보드 → Authentication → Providers → Custom provider 추가
   - 유형: OAuth2
   - 식별자: **`custom:naver`** (앱 코드와 일치해야 함)
   - Authorization URL: `https://nid.naver.com/oauth2.0/authorize`
   - Token URL: `https://nid.naver.com/oauth2.0/token`
   - Userinfo URL: `https://openapi.naver.com/v1/nid/me`
4. 로그인 시험. **확인 필요:** 네이버의 사용자 정보 응답은 `{"response": {id, email, ...}}`처럼 한 겹 감싸져 있다. Supabase가 이 형식을 읽지 못해 실패하면, 응답을 펼쳐 주는 Edge Function을 만들고 Userinfo URL을 그 함수 주소로 바꾼다.

### 등록 후 확인

- Android 실기기에서 세 버튼 모두 로그인 → 앱 복귀 → 홈에 이메일 표시
- Authentication → Users에서 provider별 사용자 생성 확인
