import 'package:material_ui/material_ui.dart';

/// 디자인 토큰과 ThemeData. 값의 근거는 docs/design/DESIGN.md.
abstract final class Palette {
  // 라이트: 종이와 잉크
  static const paper = Color(0xFFF6F2EA);
  static const paperLow = Color(0xFFF0EBE1);
  static const paperHigh = Color(0xFFE7DFD1);
  static const ink = Color(0xFF26221C);
  static const inkSoft = Color(0xFF6E665A);
  static const line = Color(0xFFD9CFBF);
  static const ribbon = Color(0xFFA84E36); // 책갈피 끈

  // 다크: 밤의 레코드
  static const night = Color(0xFF17150F);
  static const nightLow = Color(0xFF201D17);
  static const nightHigh = Color(0xFF2E2A22);
  static const moon = Color(0xFFECE5D8);
  static const moonSoft = Color(0xFFA79E8F);
  static const nightLine = Color(0xFF3D382F);
  static const ember = Color(0xFFE0896C);

  static const vinyl = Color(0xFF1A1714); // LP 판, 라이트와 다크 공통
}

/// 표지와 LP만 갖는 그림자(docs/design/DESIGN.md)
const coverShadow = [
  BoxShadow(color: Color(0x2E000000), blurRadius: 12, offset: Offset(0, 4)),
];

ThemeData _build(Brightness b) {
  final light = b == Brightness.light;
  final scheme = ColorScheme.fromSeed(seedColor: Palette.ribbon, brightness: b)
      .copyWith(
        primary: light ? Palette.ribbon : Palette.ember,
        onPrimary: light ? Colors.white : Palette.night,
        surface: light ? Palette.paper : Palette.night,
        onSurface: light ? Palette.ink : Palette.moon,
        onSurfaceVariant: light ? Palette.inkSoft : Palette.moonSoft,
        surfaceContainerLowest: light ? Palette.paper : Palette.night,
        surfaceContainerLow: light ? Palette.paperLow : Palette.nightLow,
        surfaceContainer: light ? Palette.paperLow : Palette.nightLow,
        surfaceContainerHigh: light ? Palette.paperHigh : Palette.nightHigh,
        surfaceContainerHighest: light ? Palette.paperHigh : Palette.nightHigh,
        outline: light ? Palette.inkSoft : Palette.moonSoft,
        outlineVariant: light ? Palette.line : Palette.nightLine,
      );
  const stadium = StadiumBorder();
  const buttonSize = Size(64, 52);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    // 글꼴은 시스템 기본(Android Noto Sans KR, iOS Apple SD Gothic Neo). 크기와 굵기만 정한다.
    textTheme: const TextTheme(
      displayMedium: TextStyle(
        fontSize: 48,
        fontWeight: FontWeight.w300,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5),
      bodySmall: TextStyle(fontSize: 12, height: 1.4),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: stadium,
        minimumSize: buttonSize,
        enableFeedback: false,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: stadium,
        enableFeedback: false,
        minimumSize: buttonSize,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: stadium, enableFeedback: false),
    ),
    // 버튼을 눌러도 소리를 내지 않는다(Android 시스템 클릭음 끔). 탭 전환 소리는 page_sound.dart.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(enableFeedback: false),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(enableFeedback: false),
    ),
    listTileTheme: const ListTileThemeData(enableFeedback: false),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      enableFeedback: false,
      elevation: 0,
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const CircleBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      elevation: 0,
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.14),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: scheme.outlineVariant,
      indicatorColor: scheme.primary,
      labelColor: scheme.onSurface,
      unselectedLabelColor: scheme.onSurfaceVariant,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
      linearMinHeight: 3,
      borderRadius: BorderRadius.circular(2),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
  );
}

final lightTheme = _build(Brightness.light);
final darkTheme = _build(Brightness.dark);
