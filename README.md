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

## 어떻게 고르나

곡을 고르는 시간은 아깝지만 분위기는 중요한 사람을 위해, 사라락은 세 가지를 보고 무드를 정합니다.

| 보는 것 | 어디서 | 예 |
|---|---|---|
| 장르 | 책을 등록할 때 고른 장르 묶음 | 문학과 에세이, SF와 판타지, 시 |
| 날씨 | 지금 위치의 날씨 (OpenWeatherMap) | 맑음, 흐림, 비, 눈 |
| 시간대 | 기기 시계 | 아침, 낮, 저녁, 밤 |

무드가 정해지면 같은 무드의 가사 없는 연주곡이 차례로 나오고, 환경음(빗소리, 카페 소음 같은) 하나가 세션 내내 깔립니다. 고른 이유는 세션 화면에 아이콘으로만 보입니다.

읽기를 끝내면 읽은 시간, 페이지, 그때의 날씨와 곡이 한 장의 기록이 됩니다. 기록 탭에서 그 세션의 소리를 그대로 다시 들을 수 있습니다.

더 자세한 기획은 [docs/PROJECT.md](docs/PROJECT.md), 구조와 구현 규칙은 [docs/TECH.md](docs/TECH.md), 색과 글꼴은 [docs/design/DESIGN.md](docs/design/DESIGN.md)에 있습니다.

```
app/        Flutter 앱 (Android 우선, iOS는 시뮬레이터 확인용)
supabase/   DB 마이그레이션, Edge Functions
docs/       기획, 기술, 디자인 문서
```

## 개발 환경 설정

다른 머신에서 사라락을 빌드하고 실행하기 위한 환경 정리. (기준: 2026-12-01, macOS arm64)

### 필요 도구와 검증된 버전

| 도구 | 버전 | 용도 |
|---|---|---|
| FVM | 4.3.2 | Flutter 버전 관리 (`.fvmrc` → `3.50.1`) |
| Flutter / Dart | 3.50.1 (stable) / 3.14.0 | 앱. `pubspec.yaml`은 Dart `^3.13.7` 요구 |
| JDK | 21 | Android 빌드 |
| Android SDK | 36.1.0 | compile/min SDK는 Flutter 기본값 사용 |
| Xcode / CocoaPods | 27.2 / 1.17.0 | iOS 시뮬레이터 확인용 (macOS만) |
| Supabase CLI | 3.0.0 | 로컬 스택, 마이그레이션 |
| Docker | 29.x | (선택) 로컬 Supabase 스택용 |
| Python | 3.13 | librosa 음원 분석 스크립트 |

Flutter 버전은 `app/.fvmrc`에 3.50.1로 고정한다. `fvm install`이 그 버전을 받는다. 올릴 때는 `fvm use <버전>` 후 analyze, test, 릴리스 빌드를 확인하고 `.fvmrc`와 이 표를 함께 고친다.

### 설치 순서

```bash
# 1. 도구 (macOS 예시)
brew install fvm supabase/tap/supabase cocoapods
# Docker Desktop, Android Studio(SDK 36 + cmdline-tools), Xcode는 별도 설치

# 2. 저장소
git clone https://github.com/sunwoo07/sararak.git && cd sararak

# 3. Flutter
cd app
fvm install            # .fvmrc 기준
fvm flutter doctor     # 모든 항목 ✓ 확인, 안 되면 `fvm flutter doctor --android-licenses`
fvm flutter pub get
```

### 환경 변수

키는 커밋하지 않는다. 예시 파일을 복사해 채운다.

```bash
cp app/.env.example app/.env
```

| 키 | 값 |
|---|---|
| `SUPABASE_URL` | Supabase 대시보드 → Project Settings → API |
| `SUPABASE_PUBLISHABLE_KEY` | 같은 화면의 publishable key (`sb_publishable_...`) |

앱은 `--dart-define-from-file`로 값을 주입받는다. 빠뜨리면 디버그 모드에서 assert로 실패한다.

### 실행

```bash
cd app
fvm flutter run --dart-define-from-file=.env   # Android 우선
fvm flutter analyze && fvm flutter test
```

- 바코드 스캔(`mobile_scanner`)은 실기기에서만 동작한다.
- iOS는 시뮬레이터에서만 확인한다.

### Supabase

개발은 원격 프로젝트로 한다. 새 머신에서는 연결만 하면 된다.

```bash
supabase link --project-ref chxtjflhcprcktaixzmy   # 1회
supabase db push               # supabase/migrations 적용
```

로컬 스택은 **선택**이다. 마이그레이션을 production에 올리기 전에 시험하거나 Edge Function을 로컬에서 돌릴 때만 쓴다.

```bash
supabase start                 # Docker 실행 중이어야 함
supabase status                # 출력된 API URL, publishable key를 app/.env에 넣는다
```

## 출처

- 도서 정보: [YES24 Open API](https://www.yes24.com)
- 음원: 연주곡과 환경음의 제목, 작가, 라이선스는 앱의 크레딧 화면에 있습니다.
