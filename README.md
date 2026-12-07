<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/logo_dark.svg">
    <img src="docs/readme/logo.svg" alt="사라락" width="240">
  </picture>
</p>

<h3 align="center">비 오던 11월 밤, 이 책을 이 소리로 읽었다.</h3>

<p align="center">
책을 펼치면 장르와 날씨, 시간대에 맞는 연주곡과 환경음이 흐르고<br>
그 소리가 독서 기록과 함께 남는 앱입니다.
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/home_dark.png">
    <img src="docs/readme/home.png" alt="홈: 이어 읽을 책과 최근 몇 주의 독서량" width="30%">
  </picture>
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/session_dark.png">
    <img src="docs/readme/session.png" alt="독서 세션: 표지 옆에서 도는 LP와 지금 곡" width="30%">
  </picture>
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/records_dark.png">
    <img src="docs/readme/records.png" alt="기록: 달력과 그날의 세션, 그때의 소리 다시 듣기" width="30%">
  </picture>
</p>

<p align="center"><sub>오픈소스기초설계 9조</sub></p>

## 설치

### 앱 받기 (Android)

1. [Releases](https://github.com/sunwoo07/sararak/releases/latest)에서 기기에 맞는 APK를 받습니다. 대부분의 휴대폰은 `sararak-<버전>-arm64-v8a.apk`, 오래된 32비트 기기는 `armeabi-v7a`, 에뮬레이터는 `x86_64`입니다.
2. 파일을 열고, 처음이라면 "출처를 알 수 없는 앱 설치"를 허용합니다.
3. 이메일과 비밀번호로 가입하고, 인증 메일의 링크를 누르면 앱으로 돌아와 로그인됩니다.

위치 권한은 날씨를 보기 위해서만 쓰며, 거부해도 장르와 시간대만으로 곡을 고릅니다. 버전별 변화는 [CHANGELOG.md](CHANGELOG.md)에 있습니다.

## 어떻게 고르나

곡을 고르는 시간은 아깝지만 분위기는 중요한 사람을 위해, 사라락은 세 가지를 보고 무드를 정합니다.

| 보는 것 | 어디서 | 예 |
|---|---|---|
| 장르 | 책을 등록할 때 고른 장르 묶음 | 문학과 에세이, SF와 판타지, 시 |
| 날씨 | 지금 위치의 날씨 (OpenWeatherMap) | 맑음, 흐림, 비, 눈 |
| 시간대 | 기기 시계 | 아침, 낮, 저녁, 밤 |

무드가 정해지면 같은 무드의 가사 없는 연주곡이 차례로 나오고, 환경음(빗소리, 카페 소음 같은) 하나가 세션 내내 깔립니다. 고른 이유는 세션 화면에 아이콘으로만 보입니다. 세션 끝에 남긴 평가(좋아요, 별로)는 다음 선곡에 반영됩니다.

읽는 동안 화면을 끄거나 홈으로 내려가도 소리와 타이머는 이어지고, 홈 아래 막대나 알림을 누르면 세션으로 돌아옵니다. 읽기를 끝내면 읽은 시간, 페이지, 그때의 날씨와 곡이 한 장의 기록이 됩니다. 기록 탭에서 그 세션의 소리를 그대로 다시 들을 수 있습니다.

책은 바코드를 찍거나 제목으로 검색해 등록하고(YES24), 검색되지 않는 책은 직접 입력합니다.

## 구조

```
app/        Flutter 앱 (Android 우선, iOS는 시뮬레이터 확인용)
supabase/   DB 마이그레이션, Edge Functions (book: 도서 검색, weather: 날씨)
tools/      음원 분석 스크립트(tracks), Android 화면 확인 도우미(android)
docs/       기획, 기술, 디자인 문서
```

더 자세한 기획은 [docs/PROJECT.md](docs/PROJECT.md), 구조와 구현 규칙은 [docs/TECH.md](docs/TECH.md), 색과 글꼴은 [docs/design/DESIGN.md](docs/design/DESIGN.md)에 있습니다.

## 개발 환경 설치

다른 머신에서 사라락을 빌드하고 실행하기 위한 순서입니다. (기준: 2026-12-07, macOS arm64)

### 필요 도구

| 도구 | 버전 | 용도 |
|---|---|---|
| FVM | 4.3.2 | Flutter 버전 관리 (`app/.fvmrc` → `3.50.1`) |
| Flutter / Dart | 3.50.1 (stable) / 3.14.0 | 앱. `pubspec.yaml`은 Dart `^3.13.7` 요구 |
| JDK | 21 | Android 빌드 |
| Android SDK | 36.1.0 | compile/min SDK는 Flutter 기본값 |
| Xcode / CocoaPods | 27.2 / 1.17.0 | iOS 시뮬레이터 확인용 (macOS만) |
| Supabase CLI | 3.0.0 | 마이그레이션, Edge Functions 배포 |
| Docker | 29.x | (선택) 로컬 Supabase 스택 |
| Python | 3.13 | (선택) 곡을 추가할 때만, librosa 음원 분석 |

### 1. 저장소와 Flutter

```bash
brew install fvm supabase/tap/supabase cocoapods
# Docker Desktop, Android Studio(SDK 36 + cmdline-tools), Xcode는 따로 설치

git clone https://github.com/sunwoo07/sararak.git && cd sararak
cd app
fvm install            # .fvmrc의 버전을 받는다
fvm flutter doctor     # 안 되는 항목이 있으면 `fvm flutter doctor --android-licenses`
fvm flutter pub get
```

Flutter를 올릴 때는 `fvm use <버전>` 후 analyze, test, 릴리스 빌드를 확인하고 `.fvmrc`와 위 표를 함께 고칩니다.

### 2. 앱 환경 변수

키는 커밋하지 않습니다. 예시 파일을 복사해 채웁니다.

```bash
cp app/.env.example app/.env
```

| 키 | 값 |
|---|---|
| `SUPABASE_URL` | Supabase 대시보드 → Project Settings → API |
| `SUPABASE_PUBLISHABLE_KEY` | 같은 화면의 publishable key (`sb_publishable_...`) |

앱은 `--dart-define-from-file`로 값을 받습니다. 빠뜨리면 디버그 모드에서 assert로 실패합니다.

### 3. Supabase

개발은 원격 프로젝트로 합니다. 새 머신에서는 연결만 하면 됩니다.

```bash
supabase link --project-ref chxtjflhcprcktaixzmy   # 1회
supabase db push                                    # supabase/migrations 적용
supabase functions deploy book weather              # Edge Functions를 바꿨을 때
```

외부 API 키는 앱이 아니라 Edge Functions의 시크릿으로만 둡니다. 새 프로젝트를 만든다면 한 번 등록합니다.

```bash
supabase secrets set YES24_API_KEY=... OPENWEATHER_API_KEY=...
```

가입 인증 메일이 앱으로 돌아오도록 대시보드 Authentication → URL Configuration의 Redirect URLs에 `app.sararak.sararak://login-callback`을 넣습니다.

로컬 스택은 선택입니다. 마이그레이션을 올리기 전에 시험하거나 Edge Function을 로컬에서 돌릴 때만 씁니다.

```bash
supabase start      # Docker 실행 중이어야 함
supabase status     # 출력된 API URL, publishable key를 app/.env에 넣는다
```

### 4. 실행과 테스트

```bash
cd app
fvm flutter run --dart-define-from-file=.env   # Android 우선
fvm flutter analyze && fvm flutter test
```

- 바코드 스캔은 실기기에서만 동작합니다.
- iOS는 시뮬레이터에서만 확인합니다. 소리, 백그라운드 재생, 미디어 알림은 Android 에뮬레이터에서 봅니다.

### 곡 추가 (선택)

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r tools/tracks/requirements.txt
python tools/tracks/analyze.py manifest.csv audio/ > seed.sql   # 형식은 tools/tracks/manifest.example.csv
```

`seed.sql`은 커밋하지 않습니다. 음원은 CC0를 우선 쓰고 CC BY는 출처 표기 조건으로만 쓰며, 출처는 [ATTRIBUTION.md](ATTRIBUTION.md)에 적습니다.

## 릴리스

`app/pubspec.yaml`의 `version`(빌드 번호도 1 올림)과 [CHANGELOG.md](CHANGELOG.md) 맨 위 항목을 같은 커밋에서 고쳐 main에 푸시하면, GitHub Actions가 ABI별 APK를 빌드해 `v<버전>` 태그와 Release를 만듭니다. 필요한 저장소 시크릿과 서명 키 설정은 [docs/TECH.md](docs/TECH.md)의 "릴리스 빌드"에 있습니다.

## 출처

- 도서 정보: [YES24 Open API](https://www.yes24.com)
- 날씨: [OpenWeatherMap](https://openweathermap.org)
- 음원과 효과음: 제목, 작가, 라이선스는 [ATTRIBUTION.md](ATTRIBUTION.md)와 앱의 크레딧 화면에 있습니다.

### 주요 오픈소스

| 이름 | 쓰는 곳 | 라이선스 |
|---|---|---|
| [Flutter](https://flutter.dev) | 앱 전체 | BSD-3-Clause |
| [supabase_flutter](https://pub.dev/packages/supabase_flutter) | 로그인, DB, 음원 저장소 연결 | MIT |
| [just_audio](https://pub.dev/packages/just_audio), [audio_session](https://pub.dev/packages/audio_session), [audio_service](https://pub.dev/packages/audio_service) | 연주곡과 환경음 재생, 백그라운드 재생 | MIT |
| [mobile_scanner](https://pub.dev/packages/mobile_scanner) | ISBN 바코드 인식 | BSD-3-Clause |
| [geolocator](https://pub.dev/packages/geolocator) | 날씨 조회용 위치 | MIT |
| [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) | 상태 관리 | MIT |
| [go_router](https://pub.dev/packages/go_router), [url_launcher](https://pub.dev/packages/url_launcher), [shared_preferences](https://pub.dev/packages/shared_preferences), [material_ui](https://pub.dev/packages/material_ui) | 화면 이동, 외부 링크, 설정 저장, UI | BSD-3-Clause |
| [cupertino_icons](https://pub.dev/packages/cupertino_icons) | 아이콘 | MIT |
| [librosa](https://librosa.org) | 음원 분석 스크립트(`tools/tracks`) | ISC |

전체 목록과 원문은 앱의 라이선스 화면에서 볼 수 있습니다. 버전은 `app/pubspec.lock`에 있습니다.

## AI 도구 사용

개발에 [Claude Code](https://claude.com/claude-code)(Claude Opus 5.5)를 썼습니다.

- 범위: 구현 계획 작성(`docs/superpowers/`), 코드 작성과 리팩터링, 테스트 작성, 코드 리뷰, 문서 초안.
- 표시: AI가 함께 작성한 커밋에는 `Co-Authored-By: Claude` 줄이 붙어 있습니다(`git log --grep=Co-Authored-By`).
- 검토: 기획, 선곡 규칙, 음원 선별은 팀이 정했습니다. AI가 만든 변경은 팀원이 읽고 테스트를 통과시킨 뒤, iOS 시뮬레이터와 Android 에뮬레이터에서 직접 눌러 확인하고 커밋했습니다.

## 라이선스

코드는 [MIT](LICENSE)입니다. 음원과 효과음은 각자의 라이선스(CC0, CC BY)를 따르며 [ATTRIBUTION.md](ATTRIBUTION.md)에 적혀 있습니다.
