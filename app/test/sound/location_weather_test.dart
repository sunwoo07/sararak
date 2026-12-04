import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sararak/features/sound/location_weather.dart';
import 'package:sararak/features/sound/sound_types.dart';

Position _at(DateTime t) => Position(
  latitude: 37.5,
  longitude: 127,
  timestamp: t,
  accuracy: 0,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  test('마지막 위치는 1시간 안의 것만 쓴다', () {
    final now = DateTime(2026, 12, 2, 12);
    expect(isFresh(null, now), isFalse);
    expect(
      isFresh(_at(now.subtract(const Duration(minutes: 59))), now),
      isTrue,
    );
    expect(isFresh(_at(now.subtract(const Duration(hours: 2))), now), isFalse);
  });

  test('날씨는 30분, 실패는 5분 기억하고 받는 중이면 같이 기다린다', () async {
    var now = DateTime(2026, 12, 2, 12);
    var calls = 0;
    Weather? next = Weather.values.first;
    final c = WeatherCache(() async {
      calls++;
      return next;
    }, now: () => now);

    await Future.wait([c.get(), c.get()]);
    expect(calls, 1);
    now = now.add(const Duration(minutes: 29));
    await c.get();
    expect(calls, 1);
    now = now.add(const Duration(minutes: 2));
    next = null;
    expect(await c.get(), isNull);
    expect(calls, 2);
    now = now.add(const Duration(minutes: 4));
    expect(await c.get(), isNull);
    expect(calls, 2);
    now = now.add(const Duration(minutes: 2));
    await c.get();
    expect(calls, 3);
  });

  test('늦게 도착한 날씨는 실패 기억을 덮고 알린다', () async {
    var now = DateTime(2026, 12, 2, 12);
    var calls = 0;
    final c = WeatherCache(() async {
      calls++;
      return null;
    }, now: () => now);

    expect(await c.get(), isNull);
    final heard = c.late.first;
    c.arrived(Weather.rain);
    expect(await heard, Weather.rain);
    expect(await c.get(), Weather.rain);
    now = now.add(const Duration(minutes: 29));
    expect(await c.get(), Weather.rain);
    expect(calls, 1);
  });
}
