import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../main.dart';
import 'sound_types.dart';

/// 받은 날씨는 30분(서버 캐시와 같은 길이), 실패는 5분 쓴다. 받는 중이면 그 결과를 같이 기다린다.
final _cache = WeatherCache(_uncached);
Future<Weather?> currentWeather() => _cache.get();

/// 세션 컨트롤러가 쓰는 날씨 캐시. 테스트에서 바꿔 끼운다.
final weatherCacheProvider = Provider((ref) => _cache);

/// 홈에서 미리 받아 "읽기 시작"이 날씨를 기다리지 않게 한다.
/// 권한을 아직 받지 않았으면 묻지 않는다(권한 창은 읽기 시작 때).
Future<void> prefetchWeather() async {
  try {
    final p = await Geolocator.checkPermission();
    if (p == LocationPermission.whileInUse || p == LocationPermission.always) {
      await currentWeather();
    }
  } catch (_) {}
}

class WeatherCache {
  WeatherCache(this._load, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Future<Weather?> Function() _load;
  final DateTime Function() _now;
  Future<Weather?>? _f;
  DateTime? _until; // 받는 중이면 null
  final _late = StreamController<Weather>.broadcast();
  Stream<Weather> get late => _late.stream;

  /// 기다리기를 포기한 뒤 도착한 날씨. 실패로 기억하지 않고 30분 쓴다.
  void arrived(Weather w) {
    _f = Future.value(w);
    _until = _now().add(const Duration(minutes: 30));
    _late.add(w);
  }

  Future<Weather?> get() {
    final f = _f, until = _until;
    if (f != null && (until == null || _now().isBefore(until))) return f;
    _until = null;
    final next = _f = _load();
    // 실패도 잠깐 기억한다: 위치가 안 잡히는 곳에서 누를 때마다 5초씩 기다리지 않게
    next.then((w) {
      if (identical(_f, next)) {
        _until = _now().add(Duration(minutes: w == null ? 5 : 30));
      }
    });
    return next;
  }
}

/// 권한 거부, 위치 실패, 함수 실패, 5초 초과는 모두 null(날씨 없이 매칭).
/// 5초는 권한에 답한 뒤부터 센다. 권한 창에서 고민하는 시간은 기다린다.
Future<Weather?> _uncached() async {
  try {
    if (!await _allowed()) return null;
    final f = _fetch();
    return await f.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        // 첫 위치 잡기는 5초를 넘기기도 한다. 받던 것은 버리지 않는다
        f.then((w) => w == null ? null : _cache.arrived(w), onError: (_) {});
        return null;
      },
    );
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
