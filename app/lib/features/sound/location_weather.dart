import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../main.dart';
import 'sound_types.dart';

/// 권한 거부, 위치 실패, 함수 실패, 5초 초과는 모두 null(날씨 없이 매칭)
Future<Weather?> currentWeather() async {
  try {
    return await _fetch().timeout(const Duration(seconds: 5));
  } catch (_) {
    return null;
  }
}

Future<Weather?> _fetch() async {
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) {
    perm = await Geolocator.requestPermission();
  }
  if (perm == LocationPermission.denied ||
      perm == LocationPermission.deniedForever) {
    return null;
  }
  final pos =
      await Geolocator.getLastKnownPosition() ??
      await Geolocator.getCurrentPosition(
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
