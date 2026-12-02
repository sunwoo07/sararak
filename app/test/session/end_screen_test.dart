import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/end_input.dart';
import 'package:sararak/features/session/end_screen.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

Future<List<({int? endPage, bool? liked})>> pumpEnd(
  WidgetTester tester, {
  required int minutes,
  required int prefill,
  bool finished = false,
  List<({int? rating, String? review})>? reviews,
  List<int>? done,
  List<int>? left,
  bool fail = false,
}) async {
  final calls = <({int? endPage, bool? liked})>[];
  final now = DateTime.now();
  await tester.pumpWidget(
    MaterialApp(
      home: EndScreen(
        args: EndArgs(
          row: SessionRow(
            id: 's',
            isbn: 'i',
            startedAt: now.subtract(Duration(minutes: minutes)),
            mood: Mood.calm,
            dayPart: DayPart.night,
            ambientKey: 'rain',
          ),
          book: MyBook(
            isbn: 'i',
            title: 'T',
            pages: 280,
            currentPage: prefill,
            addedAt: DateTime(2026),
          ),
          endedAt: now,
          trackTitle: 'Low Cello No.3',
          ambientTitle: '빗소리',
        ),
        onSave: ({endPage, liked}) async {
          calls.add((endPage: endPage, liked: liked));
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (fail) throw Exception('offline');
          return finished;
        },
        onLeave: () => left?.add(1),
        onReview: ({rating, review}) async {
          reviews?.add((rating: rating, review: review));
        },
        onDone: () => done?.add(1),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('읽은 시간과 미리 채운 페이지를 보여준다', (tester) async {
    await pumpEnd(tester, minutes: 42, prefill: 120);
    expect(find.text('42분'), findsOneWidget);
    expect(find.widgetWithText(TextField, '120'), findsOneWidget);
    expect(find.textContaining('280'), findsOneWidget);
  });

  testWidgets('1분 미만이면 안내를 보이고 소리 평가는 숨긴다', (tester) async {
    await pumpEnd(tester, minutes: 0, prefill: 120);
    expect(find.text('1분이 안 되어 읽은 시간은 기록하지 않아요'), findsOneWidget);
    expect(find.byTooltip('소리가 좋았어요'), findsNothing);
    expect(find.text('Low Cello No.3'), findsNothing);
    expect(find.widgetWithText(TextField, '120'), findsOneWidget);
  });

  testWidgets('전체 페이지를 넘으면 안내하고 저장을 막는다', (tester) async {
    final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
    await tester.enterText(find.byType(TextField), '300');
    await tester.pump();
    expect(find.text('전체 280쪽보다 클 수 없어요'), findsOneWidget);
    await tester.tap(find.text('저장'));
    await tester.pump();
    expect(calls, isEmpty);
    await tester.enterText(find.byType(TextField), '280');
    await tester.pump();
    expect(find.text('전체 280쪽보다 클 수 없어요'), findsNothing);
  });

  testWidgets('건너뛰기는 시간만 저장하고 페이지와 평가는 비운다', (tester) async {
    final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
    await tester.tap(find.byIcon(Icons.thumb_up));
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(calls.single, (endPage: null, liked: null));
  });

  testWidgets('저장은 입력값과 좋아요를 보낸다', (tester) async {
    final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
    await tester.enterText(find.byType(TextField), '158');
    await tester.tap(find.byIcon(Icons.thumb_up));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(calls.single, (endPage: 158, liked: true));
  });

  testWidgets('좋아요를 다시 누르면 해제', (tester) async {
    final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
    await tester.tap(find.byIcon(Icons.thumb_down));
    await tester.tap(find.byIcon(Icons.thumb_down));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(calls.single, (endPage: 120, liked: null));
  });

  testWidgets('저장을 두 번 눌러도 한 번만 저장', (tester) async {
    final calls = await pumpEnd(tester, minutes: 42, prefill: 120);
    await tester.tap(find.text('저장'));
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(calls.length, 1);
  });

  testWidgets('완독이면 다 읽었어요 단계로 바뀐다', (tester) async {
    final done = <int>[];
    await pumpEnd(
      tester,
      minutes: 42,
      prefill: 280,
      finished: true,
      done: done,
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('다 읽었어요'), findsOneWidget);
    expect(done, isEmpty);
  });

  testWidgets('완독 단계 건너뛰기는 리뷰 없이 끝낸다', (tester) async {
    final done = <int>[];
    final reviews = <({int? rating, String? review})>[];
    await pumpEnd(
      tester,
      minutes: 42,
      prefill: 280,
      finished: true,
      done: done,
      reviews: reviews,
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(reviews, isEmpty);
    expect(done.length, 1);
  });

  testWidgets('완독이 아니면 바로 끝낸다', (tester) async {
    final done = <int>[];
    await pumpEnd(tester, minutes: 42, prefill: 120, done: done);
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('다 읽었어요'), findsNothing);
    expect(done.length, 1);
  });

  testWidgets('완독 단계 저장은 별점을 리뷰로 보내고 끝낸다', (tester) async {
    final done = <int>[];
    final reviews = <({int? rating, String? review})>[];
    await pumpEnd(
      tester,
      minutes: 42,
      prefill: 280,
      finished: true,
      done: done,
      reviews: reviews,
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_border).at(3));
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(reviews.single.rating, 4);
    expect(done.length, 1);
  });

  testWidgets('시작 페이지보다 작은 끝 페이지는 저장할 수 없다', (tester) async {
    final calls = await pumpEnd(tester, minutes: 5, prefill: 20);
    await tester.enterText(find.byType(TextField), '10');
    await tester.pump();
    expect(find.text('시작한 20쪽보다 작을 수 없어요'), findsOneWidget);
    await tester.tap(find.text('저장'));
    await tester.pump();
    expect(calls, isEmpty);
  });

  testWidgets('저장에 실패하면 나중에 저장하기로 나갈 수 있다', (tester) async {
    final left = <int>[];
    await pumpEnd(tester, minutes: 5, prefill: 20, fail: true, left: left);
    expect(find.text('나중에 저장하기'), findsNothing);
    await tester.tap(find.text('저장'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('나중에 저장하기'));
    expect(left, [1]);
  });
}
