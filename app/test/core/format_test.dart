import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/core/format.dart';

void main() {
  test('formatReadTime 경계', () {
    expect(formatReadTime(const Duration(minutes: 42)), '42분');
    expect(formatReadTime(const Duration(minutes: 59, seconds: 59)), '59분');
    expect(formatReadTime(const Duration(minutes: 60)), '1시간');
    expect(formatReadTime(const Duration(minutes: 61)), '1시간 1분');
    expect(formatReadTime(const Duration(hours: 2)), '2시간');
    expect(formatReadTime(const Duration(minutes: 72)), '1시간 12분');
  });
  test(
    'formatMonthDay',
    () => expect(formatMonthDay(DateTime(2026, 11, 7)), '11월 7일'),
  );
}
