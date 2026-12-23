import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reelcast/data/models.dart';
import 'package:reelcast/data/protected.dart';
import 'package:reelcast/data/seed_spots.dart';
import 'package:reelcast/services/astro.dart';
import 'package:reelcast/services/conditions.dart';
import 'package:reelcast/services/game_plan.dart';
import 'package:reelcast/services/tide_model.dart';

DateTime sast(int d, int h, int m) => DateTime.utc(2026, 12, d, h - 2, m);

List<Hour> _hours(List<int> times, List<double?> level) =>
    [for (var i = 0; i < times.length; i++) Hour(time: DateTime.fromMillisecondsSinceEpoch(times[i] * 1000), dayKey: '', seaLevel: level[i])];

void main() {
  final sea = (jsonDecode(File('test/fixtures/pe_sea_level.json').readAsStringSync()) as Map)['hourly'] as Map;
  final times = (sea['time'] as List).cast<int>();
  final levels = (sea['sea_level_height_msl'] as List).map((v) => (v as num?)?.toDouble()).toList();

  test('tides land within 15 min of published Port Elizabeth times', () {
    final ext = tideExtremes(_hours(times, tideHeights(times, levels, times)));
    final published = {
      sast(5, 1, 9): true, sast(5, 7, 9): false, sast(5, 13, 24): true, sast(5, 19, 54): false, sast(7, 2, 30): true, sast(7, 8, 25): false,
      sast(8, 3, 9): true, sast(8, 8, 59): false, sast(8, 15, 12): true, sast(8, 21, 26): false,
      sast(9, 3, 42): true, sast(9, 9, 33): false, sast(9, 15, 44): true, sast(9, 21, 57): false,
    };
    published.forEach((t, high) {
      final near = ext.where((e) => e.high == high).map((e) => e.time.difference(t).inMinutes.abs()).reduce((a, b) => a < b ? a : b);
      expect(near, lessThanOrEqualTo(15), reason: '$t');
    });
  });

  test('predicted tides past the model range match the hidden real data', () {
    final cut = times.length - 24 * 4;
    final masked = [for (var i = 0; i < levels.length; i++) i < cut ? levels[i] : null];
    final real = tideExtremes(_hours(times, tideHeights(times, levels, times)));
    final guess = tideExtremes(_hours(times, tideHeights(times, masked, times)));
    final from = DateTime.fromMillisecondsSinceEpoch(times[cut] * 1000);
    final late = real.where((e) => e.time.isAfter(from.add(const Duration(hours: 2)))).toList();
    expect(late.length, greaterThan(10));
    for (final e in late) {
      final near = guess.where((g) => g.high == e.high).map((g) => g.time.difference(e.time).inMinutes.abs()).reduce((a, b) => a < b ? a : b);
      expect(near, lessThanOrEqualTo(25), reason: '${e.time}');
    }
  });

  test('moonrise matches the published time for 7 Dec 2026', () {
    final rises = moonEvents(sast(7, 2, 0), sast(8, 2, 0), -33.96, 25.61).where((e) => e.label == 'Moonrise');
    expect(rises.single.time.difference(sast(7, 3, 24)).inMinutes.abs(), lessThanOrEqualTo(15));
  });

  test('no-fishing zones are flagged and legal spots are not', () {
    String? why(String id) => noFishingReason(seedSpots.firstWhere((s) => s.id == id));
    expect(why('seed-sardinia'), isNotNull);
    expect(why('seed-sundays'), isNotNull);
    expect(seedSpots.where((s) => noFishingReason(s) == null).length, seedSpots.length - 2);
  });

  test('cold water and easterlies lower the score', () {
    Hour at(double sst, double dir) => Hour(time: DateTime.utc(2026, 12, 25, 6), dayKey: 'x', wind: 15, windDir: dir, sst: sst, wave: 1);
    int score(double now, double before, double dir) =>
        scoreHour(hour: at(now, dir), prev24: at(before, dir), moon: moonPhase(DateTime.utc(2026, 12, 25)), habitat: 'surf', southCoast: true).score;
    expect(score(15, 20, 90), lessThan(score(20, 20, 270) - 15));
  });

  group('game plan', () {
    final c = Conditions.fromJson(
      jsonDecode(File('test/fixtures/weather.json').readAsStringSync()), jsonDecode(File('test/fixtures/marine.json').readAsStringSync()), 'best_match');
    final long = DateTime(2020);

    test('sessions do not overlap, are ranked, and skip past hours', () {
      final day = scoreSeries(c, 'estuary').days[2];
      final s = bestSessions(day, 3, now: long);
      expect(s, isNotEmpty);
      for (var i = 1; i < s.length; i++) {
        expect(s[i].score, lessThanOrEqualTo(s[i - 1].score));
      }
      for (final a in s) {
        expect(a.end.difference(a.start).inHours, 3);
        expect(s.where((b) => b != a && b.start.isBefore(a.end) && a.start.isBefore(b.end)), isEmpty);
      }
      expect(bestSessions(day, 3, now: day.hours.last.h.time.add(const Duration(hours: 2))), isEmpty);
    });

    test('every habitat, length and day gives an ordered plan with fish, bait and rigs', () {
      for (final hab in ['estuary', 'surf', 'rock', 'pier', 'harbour', 'freshwater', 'mixed']) {
        final ser = scoreSeries(c, hab);
        final spot = Spot(id: hab, name: hab, habitat: hab, lat: -33.97, lng: 25.03);
        for (final day in ser.days) {
          for (final hours in [2, 3, 8]) {
            for (final w in bestSessions(day, hours, night: true, now: long)) {
              final p = buildGamePlan(spot: spot, series: ser, day: day, window: w, driveMin: 45, now: long);
              expect(p.fish.length, inInclusiveRange(1, 3));
              expect(p.fish.any((f) => f.closed), isFalse);
              expect(p.baits, isNotEmpty);
              expect(p.rigs.length, 2);
              expect(p.steps.last.kind, StepKind.finish);
              expect(p.steps.any((s) => s.title.startsWith('First cast')), isTrue);
              for (var i = 1; i < p.steps.length; i++) {
                expect(p.steps[i].at.isBefore(p.steps[i - 1].at), isFalse);
              }
            }
          }
        }
      }
    });

    test('chosen target leads the plan', () {
      final ser = scoreSeries(c, 'estuary');
      final w = bestSessions(ser.days[2], 3, now: long).first;
      final p = buildGamePlan(spot: seedSpots.first, series: ser, day: ser.days[2], window: w, driveMin: 45, targetId: 'grunter', now: long);
      expect(p.fish.first.sp.id, 'grunter');
      expect(p.toText(), contains('Gamtoos'));
    });
  });
}
