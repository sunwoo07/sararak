# 사라락 디자인 명세

구현은 `app/lib/core/theme.dart`(ThemeData와 `Palette`). 눈으로 보는 시트는 `docs/design/sheet.html`, 앱 아이콘 원본은 `docs/design/app_icon.svg`.

## 방향

밤에 스탠드 아래 펼친 종이책과 옆에서 천천히 도는 LP. 바탕은 바랜 종이색, 글자는 잉크색, 강조색은 책갈피 끈 하나뿐이다. 화면에서 색을 갖는 것은 표지, LP 라벨(무드 색), 날씨 띠 세 가지로 한정하고 나머지는 모두 무채에 가까운 종이 톤으로 둔다. 장식, 그라데이션, 테두리 상자를 늘리지 않는다. 한 화면에 강조색 버튼은 하나.

## 색 토큰

화면 코드는 `Theme.of(context).colorScheme`의 역할 이름으로 쓴다. 16진 값을 화면 파일에 적지 않는다.

| 역할 (ColorScheme) | Palette 이름 | 라이트 | 다크 | 쓰는 곳 |
|---|---|---|---|---|
| surface | paper / night | `#F6F2EA` | `#17150F` | 화면 바탕, 앱바, 하단 탭 |
| surfaceContainerLow | paperLow / nightLow | `#F0EBE1` | `#201D17` | 카드, 입력칸 |
| surfaceContainerHighest | paperHigh / nightHigh | `#E7DFD1` | `#2E2A22` | 칩, 빈 잔디 칸, 진행 바 바닥, 표지 자리 |
| onSurface | ink / moon | `#26221C` | `#ECE5D8` | 본문, 제목 |
| onSurfaceVariant | inkSoft / moonSoft | `#6E665A` | `#A79E8F` | 저자, 날짜, 보조 글, 아이콘 |
| outlineVariant | line / nightLine | `#D9CFBF` | `#3D382F` | 구분선, 외곽선 버튼 테두리 |
| primary | ribbon / ember | `#A84E36` | `#E0896C` | 주 버튼, 진행 바, 선택된 탭, 잔디 |
| onPrimary | | `#FFFFFF` | `#17150F` | 주 버튼 글자 |
| (공통) | vinyl | `#1A1714` | `#1A1714` | LP 판 |

나머지 역할(secondary, error 등)은 `ColorScheme.fromSeed(ribbon)`가 만든 값을 쓴다.

### 무드 색 (LP 라벨 대체 색)

원천은 `Mood.color`(`app/lib/features/sound/sound_types.dart`). 라이트와 다크 공통. LP 라벨에만 쓰고 글자색이나 배경으로 쓰지 않는다.

| 고요 calm | 따스함 warm | 몽환 dreamy | 긴장 tense | 어둠 dark |
|---|---|---|---|---|
| `#9FB3C8` | `#D9A441` | `#B9A7D9` | `#1F5C5C` | `#2B2B2E` |
| **우수 melancholy** | **집중 focus** | **경쾌 bright** | **서사 epic** | **경이 wonder** |
| `#8A8F96` | `#7A8450` | `#E8D44D` | `#7A2E3A` | `#2E3A6B` |

### 날씨 색 (날씨 띠)

원천은 `weatherColor`(`app/lib/features/library/library_data.dart`). 공통.

| 맑음 | 흐림 | 비 | 눈 | 모름 |
|---|---|---|---|---|
| `#F2C14E` | `#9AA5B1` | `#5B7DB1` | `#DCE6F0` | `#BDBDBD` |

## 글꼴

시스템 글꼴(Android Noto Sans KR, iOS Apple SD Gothic Neo). 오프라인과 앱 크기를 위해 글꼴 파일을 넣지 않는다. 화면 코드는 `textTheme`의 이름만 쓰고 `fontSize`를 직접 적지 않는다.

| 이름 | 크기/굵기 | 쓰는 곳 |
|---|---|---|
| displayMedium | 48 / w300, 고정폭 숫자 | 세션 타이머 |
| headlineSmall | 24 / w600 | 화면 제목 ("이어서 읽을까요?") |
| titleLarge | 20 / w600 | 앱바, 책 상세 제목 |
| titleMedium | 16 / w600 | 카드 안 책 제목, 곡 이름 |
| titleSmall | 14 / w600 | 섹션 머리 ("읽는 중인 다른 책") |
| bodyLarge | 16 / 1.5 | 감상 입력, 긴 글 |
| bodyMedium | 14 / 1.5 | 기본 본문, 저자 |
| bodySmall | 12 / 1.4 | 날짜, 페이지, 출처 표기 |
| labelLarge | 15 / w600 | 버튼 |
| labelSmall | 11 / w500 | 하단 탭 이름, 격자 아래 작은 글 |

## 간격, 모서리, 그림자

- 간격 단계: 4, 8, 12, 16, 24, 32. 화면 좌우 여백 20, 섹션 사이 32, 카드 안쪽 16.
- 모서리: 표지 4, 입력칸 12, 카드 16, 바텀시트 24, 버튼과 칩은 완전 둥글게(stadium).
- 그림자: **표지와 LP만** 갖는다. `BoxShadow(color: 검정 18%, blurRadius: 12, offset: (0, 4))`. 카드, 버튼, 탭, 앱바는 그림자 없음(elevation 0). 경계는 면 색 차이로만 만든다.

## 부품

- **표지**: 2:3, 모서리 4, 위 그림자. 이미지가 없으면 surfaceContainerHighest 바탕에 `Icons.menu_book`(onSurfaceVariant). 크기 홈 이어 읽기 96, 세션 160, 서재 격자는 칸 너비, 세션 카드 48.
- **LP**: 판은 vinyl, 바깥 지름 대비 라벨 40%, 홈 하나 없이 라벨만. 홈 결 대신 판 안쪽에 아주 옅은 원 한 줄(흰색 6%). 다크에서는 판 테두리에 outlineVariant 1px로 바탕과 구분한다. 회전 한 바퀴 4초, 멈추면 그 각도에서 정지. 세션 화면에서는 표지 오른쪽 아래로 지름의 반만 나온다.
- **이유 아이콘 칩**: surfaceContainerHighest 바탕의 stadium, 안쪽 여백 가로 10 세로 4, 아이콘 16, 간격 8, 아이콘색 onSurfaceVariant. 글자 없이 아이콘만(Material Symbols, 이모지 금지). 순서 장르, 날씨, 시간대.
- **카드**: surfaceContainerLow, 모서리 16, 그림자와 테두리 없음, 안쪽 16. 카드 안에 카드를 넣지 않는다.
- **버튼**: 주 동작은 `FilledButton`(primary, 높이 52, stadium), 한 화면에 하나. 보조는 `OutlinedButton`(outlineVariant 테두리), 그 밖은 `TextButton`. 아이콘 버튼은 `IconButton` 기본, 재생과 멈춤은 `IconButton.filledTonal`.
- **하단 탭**: `NavigationBar` 높이 64, 바탕 surface, 그림자 없음, 선택 표시는 primary 14% 알약. 아이콘은 선택 시 채움, 아닐 때 외곽선.
- **잔디**: 칸 12, 간격 3, 모서리 2. 빈 날 surfaceContainerHighest, 읽은 날 primary 불투명도 30%, 60%, 100% 세 단계. 누를 수 없고 숫자를 쓰지 않는다.
- **날씨 띠**: 높이 12, 모서리 4, 세션마다 날씨 색 한 칸, 너비는 읽은 시간 비례, 칸 사이 틈 없음. 누를 수 없다.
- **진행 바**: 높이 3, 모서리 2, primary 위에 surfaceContainerHighest 바닥.

## 앱 아이콘

책 표지(ribbon) 뒤로 LP가 반쯤 나온 모습. 세션 화면의 구도와 같다. 바탕 paper, 라벨은 따스함 무드 색. 원본 `docs/design/app_icon.svg`, 1024 PNG `app/assets/icon/app_icon.png`, 적응형 전경 `app/assets/icon/app_icon_foreground.png`(배경만 뺀 것). 다시 만들 때는 SVG를 PNG로 바꾼 뒤 `cd app && fvm dart run flutter_launcher_icons`. 이 패키지가 `ios/Runner.xcodeproj/project.pbxproj`의 `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS`를 `AppIcon`으로 바꾸므로 그 변경은 되돌린다.

## 로고

앱 아이콘과 같은 상징(표지 뒤로 나온 LP)에 선으로 그린 '사라락' 글자. 글자는 글꼴이 아니라 path라서 라이선스와 기기 글꼴에 영향받지 않는다.

- 원본 `app/assets/brand/logo.svg`(상징 + 글자), `app/assets/brand/mark.svg`(상징만). 작은 크기용으로 아이콘의 홈 결과 책등은 뺐다.
- 앱에서는 PNG를 쓴다(1x, 2.0x, 3.0x, 높이 28dp 기준). 라이트 `logo.png`, `mark.png`, 다크 `logo_dark.png`, `mark_dark.png`. 다크는 글자가 moon, 판에 테두리가 있다.
- 홈 머리줄: 높이 28, 너비는 비율대로(로고 약 80, 상징 약 28). `Image.asset(dark ? 'assets/brand/logo_dark.png' : 'assets/brand/logo.png', height: 28, semanticLabel: '사라락')`. 밝기는 `Theme.of(context).brightness`.
- 둘레 여백은 상징 높이의 1/4 이상. 색을 바꾸거나 늘이거나 그림자를 넣지 않는다. 글자만 따로 쓰지 않는다.
- PNG 다시 만들기: SVG를 sharp로 높이 28, 56, 84px로 변환(다크는 글자 stroke `#ECE5D8`, 판 stroke `#5A5246`).

## 고칠 곳 (화면 파일, 이번 범위 밖)

- `app/lib/core/widgets/lp_disc.dart:61` RadialGradient 하드코딩 색을 `Palette.vinyl` 단색과 옅은 원 한 줄로, 다크에서 outlineVariant 테두리 추가, 그림자 추가.
- `app/lib/core/widgets/book_cover.dart:17` `Material(elevation: 6)`과 모서리 6을 모서리 4와 명세 그림자로. 빈 표지 아이콘색 onSurfaceVariant.
- `app/lib/core/widgets/reason_icons.dart:29` 아이콘색 onSurfaceVariant 지정.
- `app/lib/features/library/add_book_screen.dart:19` `TextStyle(fontSize: 16)`을 `textTheme.titleMedium`으로.
- `app/lib/features/library/soundtrack_strip.dart:16` 띠 높이 16을 12로.
- `app/lib/features/home/home_screen.dart` 잔디 불투명도 `[0.0, 0.3, 0.6, 1.0]`은 명세와 같다. 칸 12, 간격 3 유지.
- `app/lib/shell.dart:78` 하단 탭 아이콘을 `Icons.home_outlined` 등 선택 시 채움, 아닐 때 외곽선(`selectedIcon`)으로.
- `Mood.color`, `weatherColor`는 지금 자리에 두고 이 문서의 표와 값을 맞춘다. 옮길 필요가 생기면 `core/theme.dart`의 ThemeExtension으로.
