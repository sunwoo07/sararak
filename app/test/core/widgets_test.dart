import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/core/widgets/book_cover.dart';
import 'package:sararak/core/widgets/reason_icons.dart';
import 'package:sararak/core/widgets/yes24_credit.dart';
import 'package:sararak/features/sound/sound_types.dart';

void main() {
  testWidgets('BookCover는 url이 없으면 책 아이콘', (t) async {
    await t.pumpWidget(const MaterialApp(home: BookCover(url: null)));
    expect(find.byIcon(Icons.menu_book), findsOneWidget);
  });
  testWidgets('ReasonIcons는 날씨가 없으면 아이콘 두 개', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: ReasonIcons(
          genre: Genre.poetry,
          weather: null,
          dayPart: DayPart.night,
        ),
      ),
    );
    expect(find.byType(Icon), findsNWidgets(2));
  });
  test('맑은 저녁과 밤은 달, 낮은 해', () {
    expect(weatherIcon(Weather.clear, DayPart.night), Icons.nightlight_round);
    expect(weatherIcon(Weather.clear, DayPart.evening), Icons.nightlight_round);
    expect(weatherIcon(Weather.clear, DayPart.day), Icons.wb_sunny);
    expect(weatherIcon(Weather.rain, DayPart.night), Icons.umbrella);
  });
  testWidgets('Yes24Credit 문구', (t) async {
    await t.pumpWidget(const MaterialApp(home: Yes24Credit()));
    expect(find.text('도서 정보 제공: 예스24'), findsOneWidget);
  });
}
