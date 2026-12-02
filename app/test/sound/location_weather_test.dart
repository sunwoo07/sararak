import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sararak/features/sound/location_weather.dart';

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
}
