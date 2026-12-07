# 사라락 기술 문서

서비스 기획은 `docs/PROJECT.md`. 이 문서는 구현에 필요한 내용만 담는다.

## 명령어

```bash
cd app && fvm flutter pub get      # Flutter는 FVM(3.50.1, .fvmrc)으로 실행
cd app && fvm flutter run          # Android 우선
cd app && fvm flutter analyze && fvm flutter test
supabase db push                   # 원격 프로젝트에 마이그레이션 적용 (로컬 스택은 선택)
python tools/tracks/analyze.py manifest.csv audio/ > seed.sql   # 음원 등록 SQL (librosa 필요, seed.sql은 커밋 안 함)
```

## 구조

- `app/`: Flutter 앱. 패키지명 `sararak`, Android ID `app.sararak.sararak`. 플랫폼은 android, ios, web만 유지
- `supabase/`: DB 마이그레이션, Edge Functions, `config.toml`
- `docs/`: 문서. 기획 원본 pdf와 docx는 md로 옮겼으니 커밋하지 않음. 발표 자료(pptx, 시연 영상)는 `docs/presentation`

`app/lib`는 기능 단위로 나눈다. 폴더는 해당 기능을 구현할 때 만든다.

```
lib/
  main.dart     초기화
  router.dart   go_router
  core/         여러 기능이 실제로 공유하는 것 (supabase 클라이언트, env)
  features/
    library/    책 등록, 바코드, 도서 검색
    session/    독서 세션, 타이머, 종료 평가
    sound/      매칭, 오디오 플레이어, audio_service handler
    records/    캘린더, 리뷰
```

기능 폴더 안에 `data/domain/presentation` 같은 레이어를 미리 나누지 않는다. 파일이 많아지면 그때 나눈다.

## 스택


| 영역    | 선택                                                  | 주의                              |
| ----- | --------------------------------------------------- | ------------------------------- |
| 앱     | Flutter                                             | Android 우선, iOS는 시뮬레이터에서만 확인    |
| UI    | `material_ui`                                       | Flutter 3.47부터 `package:flutter/material.dart` 대신 씀 |
| 외부 링크 | `url_launcher`                                      | 책 상세의 YES24 상품 페이지 |
| 바코드   | `mobile_scanner`                                    | ISBN 인식. 실기기에서만 테스트 가능          |
| 오디오   | `just_audio` ×2 + `audio_service` + `audio_session` | 아래 "오디오" 항목 참고                  |
| 위치    | `geolocator`                                        | 대략적 위치만 사용 (날씨 조회용)             |
| 백엔드   | Supabase (Postgres, Auth, Storage)                  | 별도 서버를 두지 않음. 음원은 Storage에서 호스팅 |
| 서버 로직 | Edge Functions (TypeScript)                         | 외부 API 호출과 API 키 관리는 여기서만       |
| 도서    | YES24 Open API ([문서](https://developers.yes24.com/docs)) | `book` Edge Function에서만 호출. 장르 정보 없음, 출처 표기 의무 |
| 날씨    | OpenWeatherMap                                      | 지역별로 결과 캐싱                      |
| 음원 분석 | librosa (로컬 Python 스크립트)                            | 곡을 추가할 때 1회만 실행                 |


## 오디오

플레이어는 용도마다 따로 둔다.

- **세션** (`sound/session_audio.dart`): `SessionAudio`가 `audio_service` 핸들러다. `just_audio` 플레이어 두 개를 쓴다. 음악 목록은 차례로 틀고, 다 돌면 다시 섞는다. 환경음은 하나를 음량 0.35로 반복한다. 화면이 꺼져도 재생된다. 일시정지하면 포그라운드만 풀고 알림은 남긴다(`androidStopForegroundOnPause` 기본값 true. false면 끝내도 알림이 지워지지 않는다). 알림 버튼과 이어폰 버튼은 `onUserToggle`을 거쳐 세션 일시정지와 같게 동작한다. 앱 오디오 세션은 `AudioSessionConfiguration.music()`이다. iOS `UIBackgroundModes`에는 `audio`를 넣고, Android에는 `FOREGROUND_SERVICE_MEDIA_PLAYBACK` 권한을 준다.
- **다시 듣기** (`sound/replay.dart`): 세션과 섞이지 않게 별도 플레이어 두 개를 쓴다. 지난 세션의 곡을 기록된 순서로 한 번씩 튼다. 세션이 시작되거나 앱이 백그라운드로 가면 멈춘다. 동시에 하나만 재생한다.
- **탭 전환 소리** (`core/page_sound.dart`): 서재, 홈, 기록 탭을 바꿀 때 `assets/sfx/page.wav`(Freesound CC0, 출처는 `ATTRIBUTION.md`)를 낸다. 메서드 채널 `app.sararak.sararak/page_sound`로 네이티브 시스템 효과음을 부른다. iOS는 `AudioServicesPlaySystemSound`(AppDelegate)를 쓴다. just_audio는 playback 세션이라 무음 스위치를 무시하기 때문이다. Android는 sonification 속성의 `SoundPool`(MainActivity)을 쓴다. 둘 다 무음 모드를 따르고 오디오 포커스를 잡지 않아 세션 음악을 멈추지 않는다. 그 밖의 버튼은 소리가 없다(`enableFeedback: false`, Android 뷰 효과음 끔).

재생 오류 처리:

- just_audio 0.10의 재생 오류는 `errorStream`으로만 온다. 이를 `withErrors`로 상태 스트림에 합친다.
- 음악은 열리지 않는 곡을 건너뛴다. 모든 곡이 실패하면 `5초 × 실패 횟수`(최대 60초)를 쉬고 다시 연다.
- 환경음은 반복 재생이라 끊기면 스스로 돌아오지 않는다. 그래서 같은 간격으로 다시 연다.

선곡(`sound/matching.dart`): 무드는 `assets/sound_rules.json`의 장르 점수에 날씨, 시간대 보정과 평가 가중치(좋아요 +0.5, 별로 -0.5, 무드별 ±2)를 더해 최고점으로 고른다. 환경음은 무드와 별개로 날씨와 시간대로 고른다(규칙은 `PROJECT.md`). 세션에서 실제로 튼 곡 순서는 `session_tracks`에 남는다. 환경음은 `reading_sessions.ambient_id`와 `ambient_key`에 남는다. 트랙이 지워졌으면 같은 키의 다른 환경음을 쓴다. 다시 듣기와 세션 복구가 이 기록을 쓴다.

## 인증

- 앱을 쓰려면 로그인해야 한다. 로그인하지 않으면 `/login`으로 보낸다(`app/lib/router.dart`). 익명 로그인은 쓰지 않는다.
- 가입과 로그인은 이메일과 비밀번호로만 한다. 소셜 로그인은 쓰지 않는다.
- 가입 후 인증 메일의 링크를 누르면 딥링크 `app.sararak.sararak://login-callback`으로 앱에 돌아온다. 이 주소를 대시보드 Redirect URLs에 등록해야 한다.
- RLS는 `auth.uid()`를 기준으로 한다.

## 사운드 매칭

- 입력(장르, 날씨, 시간대)으로 무드 태그를 고르고, 세션 동안 그 태그의 곡을 이어서 재생한다. 환경음 1개는 날씨와 시간대로 따로 고른다. 태그와 규칙은 `PROJECT.md`의 "사운드 규칙".
- 매칭 규칙은 **JSON 설정 파일**로 관리한다. 
- 무드 태그는 8~12개로 고정한다.
- librosa로 뽑은 원본 수치(템포, 에너지, 밝기)와 태그는 **분리해서 저장**한다. 그래야 규칙이 바뀌어도 음원을 다시 분석하지 않아도 된다.
- 수치를 태그로 바꿀 때는 절댓값이 아니라 전체 곡 중 **백분위**를 기준으로 한다.
- 세션 종료 시 받은 평가는 태그 가중치에 반영해 다음 매칭을 보정한다.

## 대체 동작 (fallback)

- 위치 권한이 거부되거나 날씨 조회에 실패하면 장르와 시간대만으로 매칭한다.
- YES24에 없는 책은 제목, 저자, 페이지를 직접 입력한다(우선순위 7).
- 독서 시간은 **시작 시각을 저장해 두고 차이로 계산**한다. 타이머 누적 방식은 백그라운드에서 오차가 생기므로 쓰지 않는다.

## 도서 API (YES24)

공식 문서: https://developers.yes24.com/docs . 바꾸기 전에 문서를 다시 확인한다.

- `https://apis.yes24.com/v1`, 헤더 `X-Api-Key`(secret `YES24_API_KEY`). 검색 `goods/itemList`(`category=BOOK`), ISBN 조회 `goods/itemDetail`(`searchType=ISBN13`, `detail=Y`라야 `pages`가 온다). 응답은 `data.items[]`.
- 장르는 주지 않는다. 등록할 때 사용자가 장르 묶음을 고른다.
- 도서 정보가 보이는 화면에 예스24 출처를 표기하고 상품 상세(`books.link`)로 연결한다.
- 사용자가 등록한 책만 `books`에 저장한다(서비스 범위 캐싱은 허용, 전체 수집과 재배포는 금지).
- 한도: 하루 20,000회, 초당 10회. 알라딘 OpenAPI는 2026-10-30 종료되어 쓰지 않는다.
- 사용자별 하루(한국 날짜) 한도, 넘으면 429: 검색과 ISBN 조회 합쳐 300회, 직접 입력 책 생성 30회, weather 함수의 OpenWeather 호출(캐시 적중은 세지 않음) 100회. 요청을 검증한 뒤에만 센다. `api_quota` 테이블과 `bump_quota` 함수, 수치는 `_shared/quota.ts`.

## 화면 확인

앱을 바꾼 작업은 `fvm flutter analyze && fvm flutter test`에 더해 iOS 시뮬레이터(Device Hub)와 Android 에뮬레이터(AVD `sararak`) 양쪽에서 바뀐 화면을 직접 눌러 보고 끝낸다. 소리, 백그라운드 재생, 미디어 알림처럼 iOS 시뮬레이터에서 볼 수 없는 것은 Android에서 확인한다.

- 실행: `xcrun simctl list devices booted`로 켜진 기기를 찾고, `cd app && fvm flutter run -d <udid> --dart-define-from-file=.env`를 백그라운드로 띄워 로그를 파일로 남긴다. 기기가 꺼져 있으면 `xcrun simctl boot <udid>`.
- 조작: 시뮬레이터 화면은 Xcode의 Device Hub 앱(`com.apple.dt.Devices`) 창에 있다. `orca computer get-app-state --app com.apple.dt.Devices`로 앱 버튼이 접근성 트리에 보이고, `orca computer click --element-index`로 백그라운드에서 누른다(사용자 화면을 가져오지 않는다).
- 캡처: `xcrun simctl io booted screenshot <파일>`. 다크 모드는 `xcrun simctl ui booted appearance dark|light`, 글자 크기는 Device Hub의 Text Size 슬라이더(`orca computer set-value`, 최대 11, 기본 3).
- 코드 수정 반영: 실행 중인 `flutter run` 프로세스에 `kill -USR1`(핫 리로드) 또는 `kill -USR2`(핫 리스타트). 라우터처럼 앱 시작 때 만드는 값을 바꿨으면 리스타트.
- 넘침과 예외는 실행 로그에서 `overflowed`, `EXCEPTION`을 찾는다.
- 시뮬레이터는 실제 계정으로 로그인되어 있다. 세션 끝내기, 책 추가와 삭제처럼 기록을 바꾸는 동작은 사용자에게 묻고 한다. 끝나면 바꾼 표시 설정(다크 모드, 글자 크기)을 되돌린다.
- 소리, 바코드 카메라, 백그라운드 재생은 시뮬레이터로 확인할 수 없으니 보고에 남긴다.
- Android: AVD `sararak`(Pixel 8, Android 16)을 `~/Library/Android/sdk/emulator/emulator -avd sararak -no-boot-anim`으로 띄우고 `flutter run -d emulator-5554`. 조작은 `adb`만으로 한다(`tools/android/ui.sh`가 dump, tap, shot, errors를 묶어 둠). 요소 좌표는 `adb shell uiautomator dump`(Semantics 라벨이 `content-desc`), 누르기 `adb shell input tap x y`, 뒤로 `input keyevent BACK`, 캡처 `adb exec-out screencap -p`. 다크 모드 `adb shell cmd uimode night yes|no`, 글자 크기 `adb shell settings put system font_scale 2.0`. 에뮬레이터에서는 소리와 백그라운드 재생, 미디어 알림도 확인할 수 있다. `pm revoke`로 권한을 바꾸면 앱 프로세스가 죽으니 `flutter run`을 다시 띄운다.

## 보안과 라이선스

- API 키는 커밋하지 않는다. `.env.example`만 공개한다.
- 코드 라이선스는 MIT. 음원은 CC0를 우선 쓰고, CC BY는 출처를 표기하는 조건으로 허용한다. **NC 음원은 사용 금지.** 출처는 `ATTRIBUTION.md`에 기록한다.
## 릴리스 빌드

- 버전을 올리면 `app/pubspec.yaml`의 `version`(빌드 번호도 1 올림)과 루트 `CHANGELOG.md` 맨 위 항목을 같은 커밋에서 고친다. main에 푸시되면 `.github/workflows/release.yml`이 ABI별 APK를 빌드해 `v<버전>` 태그와 GitHub Release를 만들고, 본문은 `CHANGELOG.md`의 그 버전 절이다. 수동 실행은 main에서만 돌고, 태그가 이미 있으면 그 태그 커밋을 빌드한다(`bash .github/scripts/release-target.test.sh`로 확인). 필요한 저장소 시크릿: `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`.
- `cd app && fvm flutter build appbundle --release --dart-define-from-file=.env`(APK는 `build apk`).
- Android 업로드 키는 저장소 밖에 둔다. `app/android/key.properties`(커밋 안 함)에 `storeFile`, `storePassword`, `keyAlias`, `keyPassword`를 적으면 릴리스가 그 키로 서명되고, 파일이 없으면 디버그 키로 서명된다. 키 파일과 비밀번호는 키를 가진 사람이 따로 백업한다. 잃어버리면 같은 앱으로 업데이트를 낼 수 없다.
