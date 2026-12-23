import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reelcast/data/fish_art.dart';
import 'package:reelcast/data/fish_photos.dart';
import 'package:reelcast/data/models.dart';
import 'package:reelcast/data/species.dart';
import 'package:reelcast/services/conditions.dart';

Conditions _fixture() => Conditions.fromJson(
      jsonDecode(File('test/fixtures/weather.json').readAsStringSync()),
      jsonDecode(File('test/fixtures/marine.json').readAsStringSync()),
      'best_match',
    );

void main() {
  test('moon phase matches known dates', () {
    expect(moonPhase(DateTime.utc(2026, 11, 24, 15)).name, 'Full moon');
    expect(moonPhase(DateTime.utc(2026, 12, 9)).name, 'New moon');
    expect(moonPhase(DateTime.utc(2026, 11, 24, 15)).tideType, 'Spring tides');
  });

  test('tide extremes alternate high/low ~6.2 h apart', () {
    final ext = tideExtremes(_fixture().hours);
    expect(ext.length, greaterThan(20));
    for (var i = 1; i < ext.length; i++) {
      expect(ext[i].high, isNot(ext[i - 1].high));
      final gap = ext[i].time.difference(ext[i - 1].time).inMinutes / 60;
      expect(gap, inInclusiveRange(5.5, 7));
    }
  });

  test('scores: calm days good, gale day capped with warning', () {
    final c = _fixture();
    final ser = scoreSeries(c, 'rock');
    expect(ser.days.length, 7);
    final gale = ser.hours[110];
    expect(gale.s.score, lessThanOrEqualTo(25));
    expect(gale.s.warnings, isNotEmpty);
    expect(ser.days.where((d) => d.score >= 65).length, greaterThanOrEqualTo(4));
    expect(ser.days.any((d) => d.score <= 30), isTrue);
    for (final d in ser.days) {
      expect(d.window, isNotNull);
    }
  });

  test('species + baits for a rocky spot in November', () {
    final m = speciesFor('rock', month: 11, sst: 19.5);
    expect(m.first.likelihood, 'Common');
    expect(m.firstWhere((x) => x.sp.id == 'galjoen').closed, isTrue);
    final baits = bestBaits(m);
    expect(baits, contains('Red bait'));
    expect(baits.toSet().length, baits.length);
    expect(speciesFor('rock', country: 'us'), isEmpty);
  });

  test('every species renders a valid sprite', () {
    for (final s in species) {
      final svg = fishSvg(s);
      expect(svg, startsWith('<svg'));
      expect(svg, contains('clipPath'));
      expect(svg.contains('NaN') || svg.contains('Infinity'), isFalse, reason: s.id);
    }
  });

  test('every species has a bundled photo with a credit', () {
    expect(fishPhotos.keys.toSet(), species.map((s) => s.id).toSet());
    for (final e in fishPhotos.entries) {
      expect(File('assets/fish/${e.key}.jpg').existsSync(), isTrue, reason: e.key);
      expect(e.value.by, isNotEmpty);
    }
  });

  test('spot json roundtrip', () {
    final s = Spot.fromJson({'id': 'a', 'name': 'X', 'habitat': 'pier', 'lat': -34, 'lng': 25.5});
    expect(s.custom, isTrue);
    expect(Spot.fromJson(s.toJson()).lat, -34);
  });
}
