import 'dart:io';

import 'package:flutter/material.dart' hide Badge;
import 'package:flutter_test/flutter_test.dart';
import 'package:reelcast/data/models.dart';
import 'package:reelcast/data/seed_spots.dart';
import 'package:reelcast/data/spot_photos.dart';
import 'package:reelcast/services/achievements.dart';
import 'package:reelcast/ui/widgets/fishing_fx.dart';
import 'package:reelcast/ui/widgets/scene.dart';

void main() {
  final trips = [
    {'spotName': 'Gamtoos', 'catches': [{'speciesId': 'kob', 'length': '55', 'released': true}]},
    {'spotName': 'gamtoos', 'catches': []},
  ];

  test('spot photos exist, are credited and follow a saved spot', () {
    var n = 0;
    for (final s in seedSpots) {
      for (final p in photosOf(s)) {
        n++;
        expect(File(p.asset).existsSync(), isTrue, reason: p.asset);
        expect([p.by, p.license, p.licenseUrl, p.page].every((x) => x.isNotEmpty), isTrue, reason: p.file);
      }
    }
    expect(n, greaterThan(5));
    final pier = seedSpots.firstWhere((s) => s.id == 'seed-sharkrock');
    expect(photosOf(Spot.fromJson({...pier.toJson(), 'id': 'my-seed-sharkrock'})), isNotEmpty);
  });

  test('badges count catches, spots and blanks', () {
    final b = {for (final x in badgesFor(trips)) x.id: x};
    expect(b['first']!.earned, isTrue);
    expect(b['explorer']!.have, 1);
    expect(b['grit']!.have, 1);
    expect(b['seventy']!.earned, isFalse);
    expect(badgesFor([]).any((x) => x.earned), isFalse);
  });

  test('new species and personal bests are spotted', () {
    expect(catchHighlights(trips, 'elf', 30).newSpecies, isTrue);
    expect(catchHighlights(trips, 'kob', 60).personalBest, isTrue);
    expect(catchHighlights(trips, 'kob', 50).personalBest, isFalse);
    expect(catchHighlights(trips, 'kob', null).personalBest, isFalse);
  });

  testWidgets('scenes paint through a whole loop, and stay still with reduced motion', (t) async {
    for (final h in ['estuary', 'surf', 'rock', 'pier', 'harbour', 'freshwater', 'mixed']) {
      await t.pumpWidget(MaterialApp(home: SpotScene(h, animate: true, light: SceneLight.night)));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(seconds: 2));
      }
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const MediaQuery(data: MediaQueryData(disableAnimations: true), child: Directionality(textDirection: TextDirection.ltr, child: SpotScene('surf', animate: true))));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('celebration shows, then closes itself', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) { ctx = c; return const Scaffold(); })));
    celebrateCatch(ctx, speciesId: 'kob', length: 72, newSpecies: true);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('New species!'), findsOneWidget);
    expect(find.text('Dusky kob, 72 cm'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.text('New species!'), findsNothing);
  });
}
