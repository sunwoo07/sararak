import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../main.dart';
import 'sound_types.dart';

/// 권한 거부, 위치 실패, 함수 실패, 5초 초과는 모두 null(날씨 없이 매칭).
/// 5초는 권한에 답한 뒤부터 센다. 권한 창에서 고민하는 시간은 기다린다.
Future<Weather?> currentWeather() async {
  try {
    if (!await _allowed()) return null;
    return await _fetch().timeout(const Duration(seconds: 5));
  } catch (_) {
    return null;
  }
}

Future<bool> _allowed() async {
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) {
    perm = await Geolocator.requestPermission();
  }
  return perm != LocationPermission.denied &&
      perm != LocationPermission.deniedForever;
}

Future<Weather?> _fetch() async {
  final last = await Geolocator.getLastKnownPosition();
  final pos = isFresh(last, DateTime.now())
      ? last!
      : await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
          ),
        );
  final res = await supabase.functions.invoke(
    'weather',
    body: {'lat': pos.latitude, 'lon': pos.longitude},
  );
  return Weather.fromKey(res.data['weather'] as String?);
}

/// 마지막 위치는 1시간 안의 것만 쓴다. 며칠 지난 위치로 날씨를 묻지 않도록
bool isFresh(Position? pos, DateTime now) =>
    pos != null && now.difference(pos.timestamp) <= const Duration(hours: 1);
