import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/sound/matching.dart';
import 'package:sararak/features/sound/sound_types.dart';

Track _t(String id, String kind, List<String> moods) =>
    Track(id: id, kind: kind, title: id, url: 'u$id', moods: moods);

void main() {
  final rules = SoundRules.fromJson(
    jsonDecode(File('assets/sound_rules.json').readAsStringSync()),
  );
  final catalog = [
    _t('c1', 'music', ['calm']),
    _t('c2', 'music', ['calm', 'melancholy']),
    _t('d1', 'music', ['dark']),
    _t('a1', 'ambient', ['rain']),
  ];

  test('미스터리, 비, 밤 → 긴장과 어둠 동점 3', () {
    final s = rules.score(Genre.mystery, Weather.rain, DayPart.night, {});
    expect(s[Mood.tense], 3);
    expect(s[Mood.dark], 3);
    expect(s.values.reduce(max), 3);
  });

  test('weather null이면 날씨 점수 없이 계산', () {
    final s = rules.score(Genre.literature, null, DayPart.morning, {});
    expect(s[Mood.warm], 2);
    expect(s[Mood.bright], 1);
  });

  test('pickMood는 최고점 동점 중에서만 고른다', () {
    final picks = {
      for (var i = 0; i < 50; i++)
        pickMood({Mood.tense: 3, Mood.dark: 3, Mood.calm: 2}, Random(i)),
    };
    expect(picks, {Mood.tense, Mood.dark});
  });

  test('ratingWeights: 좋아요 +0.5, 별로 -0.5, 무드별 ±2로 자른다', () {
    final w = ratingWeights([
      for (var i = 0; i < 6; i++) (mood: Mood.calm, liked: true),
      (mood: Mood.dark, liked: false),
    ]);
    expect(w[Mood.calm], 2.0);
    expect(w[Mood.dark], -0.5);
  });

  test('사용자 가중치가 점수에 더해진다', () {
    final s = rules.score(Genre.mystery, Weather.rain, DayPart.night, {
      Mood.dark: 0.5,
    });
    expect(pickMood(s, Random(0)), Mood.dark);
  });

  test('pickAmbient', () {
    expect(pickAmbient(Weather.rain, DayPart.day, Random(0)), 'rain');
    expect(pickAmbient(Weather.snow, DayPart.night, Random(0)), 'fireplace');
    expect(pickAmbient(Weather.cloudy, DayPart.morning, Random(0)), 'wind');
    expect(pickAmbient(Weather.clear, DayPart.evening, Random(0)), 'cafe');
    expect({
      'crickets',
      'fireplace',
    }, contains(pickAmbient(Weather.clear, DayPart.night, Random(0))));
    expect({
      'cafe',
      'birds',
    }, contains(pickAmbient(null, DayPart.morning, Random(0))));
  });

  test('buildPlaylist: 무드 곡만 섞어서, 없으면 전체 음악', () {
    final p = buildPlaylist(catalog, Mood.calm, Random(0));
    expect(p.length, 2);
    expect(
      p.every((t) => t.kind == 'music' && t.moods.contains('calm')),
      isTrue,
    );
    expect(p.map((t) => t.id).toSet().length, p.length);
    expect(
      buildPlaylist(catalog, Mood.epic, Random(0)).length,
      catalog.where((t) => t.kind == 'music').length,
    );
    expect(buildPlaylist([], Mood.calm, Random(0)), isEmpty);
  });

  test('dayPartOf 경계', () {
    expect(dayPartOf(DateTime(2026, 1, 1, 4, 59)), DayPart.night);
    expect(dayPartOf(DateTime(2026, 1, 1, 5)), DayPart.morning);
    expect(dayPartOf(DateTime(2026, 1, 1, 11)), DayPart.day);
    expect(dayPartOf(DateTime(2026, 1, 1, 17)), DayPart.evening);
    expect(dayPartOf(DateTime(2026, 1, 1, 21)), DayPart.night);
  });

  test('키 문자열 왕복', () {
    expect(Genre.fromKey('sf_fantasy'), Genre.sfFantasy);
    expect(Genre.sfFantasy.key, 'sf_fantasy');
    expect(Weather.fromKey(null), isNull);
    expect(Mood.fromKey('melancholy'), Mood.melancholy);
  });

  group('pickAmbientTrack', () {
    final rain1 = Track(
      id: 'r1',
      kind: 'ambient',
      title: '빗소리 1',
      url: 'u',
      moods: ['rain'],
    );
    final rain2 = Track(
      id: 'r2',
      kind: 'ambient',
      title: '빗소리 2',
      url: 'u',
      moods: ['rain'],
    );
    final song = Track(
      id: 'm',
      kind: 'music',
      title: '곡',
      url: 'u',
      moods: ['rain'],
    );
    final all = [rain1, rain2, song];

    test('id가 목록에 있으면 그 음원', () {
      expect(
        pickAmbientTrack(all, key: 'rain', id: 'r2', rng: Random(0)),
        rain2,
      );
    });
    test('id가 없거나 지워졌으면 key의 ambient 후보 중 하나', () {
      for (final id in [null, 'gone']) {
        expect(
          [rain1, rain2],
          contains(pickAmbientTrack(all, key: 'rain', id: id, rng: Random(0))),
        );
      }
    });
    test('music은 후보가 아니다, 후보가 없으면 null', () {
      expect(
        pickAmbientTrack([song], key: 'rain', id: null, rng: Random(0)),
        isNull,
      );
    });
  });

  test('환경음은 키에 맞는 한국어 이름, 음악은 원제를 보인다', () {
    expect(_t('a', 'ambient', ['crickets']).label, '귀뚜라미 소리');
    expect(_t('b', 'ambient', ['unknown']).label, 'b');
    expect(_t('Clair de Lune', 'music', ['calm']).label, 'Clair de Lune');
  });
}
