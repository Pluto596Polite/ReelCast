// Builds a fishing-day game plan: best session windows, target fish, bait, rig and a timed step list.
import 'dart:math' as math;

import '../core/util.dart';
import '../data/models.dart';
import '../data/species.dart';
import 'astro.dart';
import 'conditions.dart';

class SessionWindow {
  final DateTime start, end;
  final int score;
  const SessionWindow(this.start, this.end, this.score);
}

/// Best non-overlapping sessions of [hours] length on a day, best first. Skips hours already gone.
List<SessionWindow> bestSessions(DaySummary day, int hours, {bool night = false, int max = 3, DateTime? now}) {
  final from = (now ?? DateTime.now()).subtract(const Duration(minutes: 30));
  final usable = day.hours.where((x) => (night || (x.h.time.hour >= 4 && x.h.time.hour <= 20)) && x.h.time.isAfter(from)).toList();
  final all = <SessionWindow>[];
  for (var i = 0; i + hours <= usable.length; i++) {
    final part = usable.sublist(i, i + hours);
    if (part.last.h.time.difference(part.first.h.time).inHours != hours - 1) continue;
    final avg = part.fold<int>(0, (s, x) => s + x.s.score) / hours;
    // One dangerous hour rules the session out.
    final worst = part.map((x) => x.s.score).reduce(math.min);
    all.add(SessionWindow(part.first.h.time, part.last.h.time.add(const Duration(hours: 1)), (worst <= 25 ? math.min(avg, 35) : avg).round()));
  }
  all.sort((a, b) => b.score.compareTo(a.score));
  final out = <SessionWindow>[];
  for (final w in all) {
    if (out.length == max) break;
    if (out.every((o) => !w.start.isBefore(o.end) || !w.end.isAfter(o.start))) out.add(w);
  }
  return out;
}

/// How far to trust a forecast this many days out.
String confidence(int daysAhead) => daysAhead <= 3 ? 'Solid forecast' : daysAhead <= 6 ? 'Fair forecast' : 'Rough outlook';

enum StepKind { prep, travel, rig, fish, tide, light, move, finish }

class PlanStep {
  final DateTime at;
  final String title, body;
  final StepKind kind;
  const PlanStep(this.at, this.title, this.body, this.kind);
  Map<String, dynamic> toJson() => {'at': at.millisecondsSinceEpoch, 'title': title, 'body': body, 'kind': kind.name, 'done': false};
}

class Rig {
  final String name, weight, leader, hook, rod;
  final bool lure;
  const Rig({required this.name, required this.weight, required this.leader, required this.hook, required this.rod, this.lure = false});
}

class GamePlan {
  final Spot spot;
  final SessionWindow window;
  final String verdict;
  final List<Factor> helping, hurting;
  final List<String> warnings, baits;
  final List<SpeciesMatch> fish;
  final List<Rig> rigs;
  final List<PlanStep> steps;
  final ScoredHour mid;
  const GamePlan({required this.spot, required this.window, required this.verdict, required this.helping, required this.hurting, required this.warnings, required this.baits, required this.fish, required this.rigs, required this.steps, required this.mid});

  String toText() {
    final b = StringBuffer()
      ..writeln('${spot.name}, ${fmtDay(window.start)} ${fmtTime(window.start)}-${fmtTime(window.end)} (${window.score}/100)')
      ..writeln('Target: ${fish.map((f) => f.sp.name).join(', ')}')
      ..writeln('Bait: ${baits.join(', ')}')
      ..writeln();
    for (final s in steps) {
      b.writeln('${fmtTime(s.at)}  ${s.title}: ${s.body}');
    }
    return b.toString();
  }
}

GamePlan buildGamePlan({required Spot spot, required Series series, required DaySummary day, required SessionWindow window, required int driveMin, String? targetId, String? country = 'za', DateTime? now}) {
  final hrs = series.hours.where((x) => !x.h.time.isBefore(window.start) && x.h.time.isBefore(window.end)).toList();
  final mid = hrs[hrs.length ~/ 2];
  final factors = _average(hrs);
  final warnings = {for (final h in hrs) ...h.s.warnings}.toList();
  final fish = _targets(spot, window, day, mid.h.sst, targetId, country);
  final maxWave = hrs.map((h) => h.h.wave ?? 0).reduce(math.max);

  return GamePlan(
    spot: spot, window: window, mid: mid, warnings: warnings, fish: fish,
    verdict: window.score >= 65 ? 'Go' : window.score >= 45 ? 'Worth a try' : 'Skip it',
    helping: (factors.where((f) => f.value >= .85).toList()..sort((a, b) => b.weight.compareTo(a.weight))).take(3).toList(),
    hurting: (factors.where((f) => f.value < .6).toList()..sort((a, b) => a.value.compareTo(b.value))).take(3).toList(),
    baits: bestBaits(fish),
    rigs: rigsFor(spot.habitat, maxWave),
    steps: _steps(spot, series, day, window, driveMin, fish, now ?? DateTime.now()),
  );
}

List<Factor> _average(List<ScoredHour> hrs) {
  final by = <String, List<Factor>>{};
  for (final h in hrs) {
    for (final f in h.s.factors) {
      (by[f.key] ??= []).add(f);
    }
  }
  return [
    for (final l in by.values)
      Factor(l.first.key, l.first.label, l.fold<double>(0, (s, f) => s + f.value) / l.length, l.first.weight, l[l.length ~/ 2].note),
  ];
}

bool _isNight(DateTime t, Day d) => t.isBefore(d.sunrise) || t.isAfter(d.sunset);
bool _isLowLight(DateTime t, Day d) => t.difference(d.sunrise).inMinutes.abs() <= 75 || t.difference(d.sunset).inMinutes.abs() <= 75;

List<SpeciesMatch> _targets(Spot spot, SessionWindow w, DaySummary day, double? sst, String? targetId, String? country) {
  final all = speciesFor(spot.habitat, month: w.start.month, sst: sst, country: country).where((m) => !m.closed).toList();
  final mid = w.start.add(w.end.difference(w.start) ~/ 2);
  double rank(SpeciesMatch m) {
    if (m.sp.id == targetId) return 99;
    final suits = m.sp.bestTime == 'any' || (m.sp.bestTime == 'night' && _isNight(mid, day.day)) ||
        (m.sp.bestTime == 'dawn' && (_isLowLight(w.start, day.day) || _isLowLight(w.end, day.day)));
    return m.p + (suits ? .15 : 0);
  }

  all.sort((a, b) => rank(b).compareTo(rank(a)));
  return all.take(3).toList();
}

/// Bait and lure set-ups. Weights stay inside a 9 ft rod's 100 g and a 7 ft lure rod's 10-30 g range.
List<Rig> rigsFor(String habitat, double waveM) => switch (habitat) {
      'freshwater' => const [
          Rig(name: 'Running-sinker bait rig', weight: '1/2 oz (14.2g)', leader: '50 cm of 0.30 mm', hook: '#4 to #1', rod: '7 ft rod'),
          Rig(name: 'Small spinner', weight: '3/8 oz (10.6g)', leader: '1 m of 0.28 mm', hook: 'On lure', rod: '7 ft lure rod', lure: true),
        ],
      'estuary' || 'harbour' => const [
          Rig(name: 'Running-sinker bait rig', weight: '1-2 oz (28-57g)', leader: '60 cm of 0.45 mm', hook: '1/0 to 3/0', rod: '9 ft rod'),
          Rig(name: 'Paddle-tail or bucktail', weight: '3/8-3/4 oz (10.6-21.3g)', leader: '1-1.5 m of 0.45 mm', hook: 'Jig head', rod: '7 ft lure rod', lure: true),
        ],
      _ => [
          Rig(name: 'Running-sinker bait rig', weight: waveM > 1.4 ? '3.5 oz (99g)' : '3 oz (85g)', leader: '60 cm of 0.50 mm', hook: habitat == 'surf' ? '2/0 to 5/0' : '#2 to 1/0', rod: '9 ft rod'),
          const Rig(name: 'Metal spoon or casting jig', weight: '3/4-1 oz (21-28g)', leader: '1 m of 0.50 mm', hook: 'On lure', rod: '7 ft lure rod', lure: true),
        ],
    };

List<PlanStep> _steps(Spot spot, Series series, DaySummary day, SessionWindow w, int driveMin, List<SpeciesMatch> fish, DateTime now) {
  const setupMin = 40;
  final arrive = w.start.subtract(const Duration(minutes: setupMin));
  final leave = arrive.subtract(Duration(minutes: driveMin));
  final eve = DateTime(w.start.year, w.start.month, w.start.day - 1, 19);
  final baits = bestBaits(fish).take(3).join(', ');
  final steps = <PlanStep>[
    if (eve.isAfter(now)) PlanStep(eve, 'Pack and get bait', 'Run the packing checklist. Bait: $baits. Tie two spare leaders and charge your phone.', StepKind.prep),
    PlanStep(leave, 'Leave home', '$driveMin min drive. Check the live score once more before you go.', StepKind.travel),
    PlanStep(arrive, 'Read the water', _readWater(spot.habitat), StepKind.move),
    PlanStep(arrive.add(const Duration(minutes: 15)), 'Rig up', 'Bait rod first, then the lure rod. Wet every knot and test it with a firm pull.', StepKind.rig),
  ];

  final cuts = _segmentStarts(series, day, w);
  for (var i = 0; i < cuts.length; i++) {
    final at = cuts[i];
    final end = i + 1 < cuts.length ? cuts[i + 1] : w.end;
    final middle = at.add(end.difference(at) ~/ 2);
    final (title, body, kind) = _phase(spot.habitat, series, day, middle, first: i == 0);
    // Same tide, new light: name what actually changed.
    final sameTide = i > 0 && steps.last.title.split(': ').last == title.split(': ').last && steps.last.title.contains(': ');
    final light = _isLowLight(middle, day.day) ? 'low light' : _isNight(middle, day.day) ? 'dark' : 'bright';
    steps.add(PlanStep(at, sameTide ? 'Light change: now $light' : title, body, kind));
  }

  final hoursLong = w.end.difference(w.start).inHours;
  if (hoursLong >= 2) {
    steps.add(PlanStep(w.start.add(const Duration(minutes: 45)), 'No bites yet? Change one thing', 'Fresh bait first, then move 30-50 m, then change depth or distance.', StepKind.move));
  }
  final events = moonEvents(w.start, w.end, spot.lat, spot.lng).where((e) => e.major);
  for (final e in events) {
    steps.add(PlanStep(e.time, '${e.label}: keep a bait in', 'Solunar tables call this a feeding peak. Evidence is thin, but it is a bad time to be re-tying.', StepKind.light));
  }
  steps
    ..add(PlanStep(w.end, 'Pack up and log it', 'Take all line and bait bags home. Log catches, bait, tide and water colour, blanks included.', StepKind.finish))
    ..sort((a, b) => a.at.compareTo(b.at));
  return steps;
}

/// Splits the session at tide turns and sunrise/sunset, keeping every part at least 40 min long.
List<DateTime> _segmentStarts(Series series, DaySummary day, SessionWindow w) {
  final marks = <DateTime>[
    ...series.extremes.map((e) => e.time),
    day.day.sunrise.add(const Duration(minutes: 75)),
    day.day.sunset.subtract(const Duration(minutes: 75)),
  ]..sort();
  final out = [w.start];
  for (final m in marks) {
    if (m.difference(out.last).inMinutes >= 40 && w.end.difference(m).inMinutes >= 40) out.add(m);
  }
  return out;
}

String _readWater(String habitat) => switch (habitat) {
      'estuary' => 'Find the channel edge, drop-offs and drains running off the banks. Look for jumping mullet.',
      'surf' => 'From high ground, find darker water between sandbanks. That is the gully fish travel along.',
      'rock' => 'Watch the sea for 15 min first. Stay well above the wet line and never turn your back on it.',
      'pier' || 'harbour' => 'Check shade lines, pylons and walls. Keep clear of boats launching.',
      'freshwater' => 'Look for reed edges, fallen trees, inflows and bubbles from feeding fish.',
      _ => 'Look for structure, colour changes and bait fish.',
    };

(String, String, StepKind) _phase(String habitat, Series series, DaySummary day, DateTime t, {required bool first}) {
  final low = _isLowLight(t, day.day), night = _isNight(t, day.day);
  final light = low
      ? ' Low light: work a lure while the bait soaks.'
      : night ? ' Dark: use a bigger, smellier bait and keep the headlamp off the water.'
          : ' Bright: fish deeper water with a longer, thinner leader.';
  final tide = habitat == 'freshwater' ? null : tideAt(series.extremes, t);
  if (tide == null) {
    return (first ? 'First cast' : 'Keep going', 'Fish close to cover before you cast far.$light', StepKind.fish);
  }
  final nearHigh = tide.nearestHighH <= 1;
  final phase = nearHigh ? 'High tide' : tide.nearestSlackH < .6 ? 'Low slack' : tide.rising ? 'Pushing tide' : 'Dropping tide';
  final body = switch ((habitat, phase)) {
    ('estuary', 'Pushing tide') => 'Fish the edges of sand and mud banks as they flood. Grunter follow the water up. Prawn on a light sinker.',
    ('estuary', 'High tide') => 'Move bait to the channel edge and drop-off. Cast slightly up-current and let it settle.',
    ('estuary', 'Dropping tide') => 'Fish drains and channel mouths where water leaves the banks. Kob and garrick wait there. Paddle-tail slow along the bottom.',
    ('estuary', _) => 'Slow period. Walk the exposed banks, note the holes and re-rig for the push.',
    ('surf', 'Pushing tide') => 'Cast into the gully, not past it. Move back as the water rises. Shorter casts often win now.',
    ('surf', 'High tide') => 'Fish are close in. Put one bait in the near gully behind the shore break.',
    ('surf', 'Dropping tide') => 'Aim at gaps in the sandbank where water rips out to sea.',
    ('surf', _) => 'Walk out only as far as is safe and place a bait in the deepest water you can reach.',
    ('rock', _) => 'Fish the white water beside gullies with small baits. If waves reach your feet, move back at once.',
    (_, 'Low slack') => 'Slow period. Drop small baits next to structure and re-rig for the push.',
    _ => 'Fish tight to walls, pylons and drop-offs. Small baits down the side, one bigger bait further out.',
  };
  return ('${first ? 'First cast' : 'Switch'}: ${phase.toLowerCase()}', '$body$light', StepKind.tide);
}
