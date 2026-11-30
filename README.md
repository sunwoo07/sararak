# 사라락 (sararak)

오픈소스기초설계 9조 프로젝트.

책 장르, 날씨, 시간대에 맞는 배경음을 자동으로 재생하는 독서 동반 앱입니다.

- 서비스 기획: [docs/PROJECT.md](docs/PROJECT.md)
- 기술 문서: [docs/TECH.md](docs/TECH.md)

```
app/        Flutter 앱 (Android 우선, iOS, web은 확인용)
supabase/   DB 마이그레이션, Edge Functions
docs/       기획과 기술 문서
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
