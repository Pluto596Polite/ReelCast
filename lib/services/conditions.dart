// Fishing logic: moon phase, tide extremes, and the 0–100 "go fishing" score.
import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/util.dart';
import '../data/models.dart';
import 'astro.dart';

const _synodic = 29.530588853;
final _knownNewMoon = DateTime.utc(2000, 1, 6, 18, 14);

class Moon {
  final double age, frac, illum, distToSyzygy;
  final String name, tideType;
  Moon(this.age, this.frac, this.illum, this.name, this.tideType, this.distToSyzygy);
}

Moon moonPhase(DateTime t) {
  final days = t.difference(_knownNewMoon).inMinutes / 1440;
  final age = ((days % _synodic) + _synodic) % _synodic;
  final frac = age / _synodic;
  final illum = (1 - math.cos(2 * math.pi * frac)) / 2;
  const names = ['New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', 'Full moon', 'Waning gibbous', 'Last quarter', 'Waning crescent'];
  final name = names[(frac * 8).round() % 8];
  // Spring tides ~ new & full moon; neap ~ quarters.
  final dist = [age, (age - _synodic / 2).abs(), _synodic - age].reduce(math.min);
  final tideType = dist < 3 ? 'Spring tides' : (dist > 5.5 ? 'Neap tides' : 'Mid tides');
  return Moon(age, frac, illum, name, tideType, dist);
}

class TideEvent {
  final bool high;
  final DateTime time;
  final double height;
  TideEvent(this.high, this.time, this.height);
}

/// High/low tides from an hourly sea-level series, refined with a parabola fit.
List<TideEvent> tideExtremes(List<Hour> hours) {
  final pts = hours.where((h) => h.seaLevel != null).toList();
  final out = <TideEvent>[];
  for (var i = 1; i < pts.length - 1; i++) {
    final a = pts[i - 1].seaLevel!, b = pts[i].seaLevel!, c = pts[i + 1].seaLevel!;
    final isHigh = b > a && b >= c, isLow = b < a && b <= c;
    if (!isHigh && !isLow) continue;
    final denom = a - 2 * b + c;
    final off = denom == 0 ? 0.0 : clampD((a - c) / (2 * denom), -0.5, 0.5);
    final step = pts[i + 1].time.difference(pts[i].time).inMilliseconds;
    out.add(TideEvent(isHigh, pts[i].time.add(Duration(milliseconds: (off * step).round())), b - (a - c) * off / 4));
  }
  return out;
}

class TideState {
  final String state;
  final bool rising;
  final double progress, nearestHighH, nearestSlackH;
  final TideEvent? prev, next;
  TideState(this.state, this.rising, this.progress, this.prev, this.next, this.nearestHighH, this.nearestSlackH);
}

TideState? tideAt(List<TideEvent> ext, DateTime t) {
  if (ext.isEmpty) return null;
  TideEvent? next, prev;
  for (final e in ext) {
    if (e.time.isAfter(t)) {
      next = e;
      break;
    }
    prev = e;
  }
  final rising = next != null ? next.high : !(prev!.high);
  final span = (prev != null && next != null) ? next.time.difference(prev.time).inMinutes : 372;
  final progress = (prev != null && next != null) ? t.difference(prev.time).inMinutes / span : 0.5;
  final nearestHigh = ext.where((e) => e.high).map((e) => e.time.difference(t).inMinutes.abs() / 60).fold<double>(99, math.min);
  final slack = math.min(prev != null ? t.difference(prev.time).inMinutes / 60 : 9.0, next != null ? next.time.difference(t).inMinutes / 60 : 9.0);
  final state = slack < 0.6 ? (rising ? 'Low slack' : 'High slack') : (rising ? 'Rising (incoming)' : 'Falling (outgoing)');
  return TideState(state, rising, progress.clamp(0, 1).toDouble(), prev, next, nearestHigh, slack);
}

class Factor {
  final String key, label, note;
  final double value, weight;
  Factor(this.key, this.label, this.value, this.weight, this.note);
}

class Score {
  final int score;
  final String label;
  final List<Factor> factors;
  final List<String> warnings;
  Score(this.score, this.label, this.factors, this.warnings);
}

double _band(double x, List<List<double>> steps) {
  for (final s in steps) {
    if (x <= s[0]) return s[1];
  }
  return steps.last[1];
}

String scoreLabel(int s) => s >= 80 ? 'Excellent' : s >= 65 ? 'Good' : s >= 45 ? 'Fair' : s >= 25 ? 'Poor' : 'Stay home';
Color scoreColor(num s) => Color(s >= 80 ? 0xFF1FBF75 : s >= 65 ? 0xFF8FD14F : s >= 45 ? 0xFFF2C14E : s >= 25 ? 0xFFF08A4B : 0xFFE5484D);

/// Weights reflect common shore-angling knowledge: moving water around high tide, low light,
/// stable-to-falling pressure, and fishable (safe) wind and swell.
///
/// [prev24] gives the water-temperature trend, [rain48] the rain of the last two days (river colour),
/// [solunar] the active moon feeding period, and [southCoast] turns on the local wind-direction rule.
Score scoreHour({required Hour hour, Hour? prev3, Hour? prev24, double? rain48, MoonEvent? solunar, bool southCoast = false, TideState? tide, required Moon moon, Day? day, String habitat = 'mixed'}) {
  final f = <Factor>[];
  final warnings = <String>[];
  void add(String k, String l, double v, double w, String n) => f.add(Factor(k, l, clampD(v, 0, 1), w, n));

  final wind = hour.wind ?? 0, gust = hour.gust ?? wind;
  add('wind', 'Wind', _band(wind, [[12, 1], [20, .85], [28, .6], [36, .35], [45, .15], [999, .03]]), 2, '${wind.round()} km/h, gusts ${gust.round()}');
  if (gust > 50) warnings.add('Gale-force gusts — dangerous on rocks and piers');

  if (southCoast && habitat != 'freshwater' && hour.windDir != null && wind >= 8) {
    // Local pattern: easterlies push in cold, clear water; westerlies warm it.
    final d = hour.windDir!;
    final east = d >= 45 && d <= 150, west = d >= 210 && d <= 315;
    add('winddir', 'Direction', west ? 1 : east ? .4 : .75, 1, '${compass(d)}: ${west ? 'warms the water' : east ? 'often brings cold, clear water' : 'neutral'}');
  }

  final sheltered = habitat == 'estuary' || habitat == 'freshwater' || habitat == 'harbour';
  if (hour.wave != null && habitat != 'freshwater') {
    final wv = hour.wave!;
    final List<List<double>> pref = habitat == 'surf'
        ? [[.4, .7], [1.6, 1.0], [2.3, .7], [3.0, .35], [99.0, .05]]
        : [[.8, 1.0], [1.5, .85], [2.2, .55], [3.0, .25], [99.0, .03]];
    add('waves', 'Swell', _band(wv, pref), sheltered ? .6 : 1.8, '${wv.toStringAsFixed(1)} m${hour.wavePeriod != null ? ' @ ${hour.wavePeriod!.round()} s' : ''}');
    if (wv > 2.8 && (habitat == 'rock' || habitat == 'pier')) warnings.add('Big swell — rock/pier fishing unsafe, freak waves likely');
  }

  final rain = hour.precip ?? 0;
  add('rain', 'Rain', _band(rain, [[0, 1], [.5, .9], [2, .65], [5, .4], [99, .2]]), 1, rain > 0 ? '${rain.toStringAsFixed(1)} mm/h' : 'Dry');
  if ((hour.code ?? 0) >= 95) warnings.add('Thunderstorm risk — carbon rods attract lightning');

  if (tide != null && habitat != 'freshwater') {
    final v = tide.nearestHighH <= 2 ? 1.0 : tide.rising ? .85 : tide.nearestSlackH < .6 ? .5 : .7;
    add('tide', 'Tide', v, 1.8,
        '${tide.state}${tide.next != null ? ', ${tide.next!.high ? 'high' : 'low'} in ${fmtDuration(tide.next!.time.difference(hour.time))}' : ''}');
  }

  final fromSun = day == null
      ? 6.0
      : math.min(hour.time.difference(day.sunrise).inMinutes.abs(), hour.time.difference(day.sunset).inMinutes.abs()) / 60;
  final night = day != null ? (hour.time.isBefore(day.sunrise) || hour.time.isAfter(day.sunset)) : !hour.isDay;
  add('light', 'Light', fromSun <= 1.5 ? 1 : night ? .75 : _band(fromSun, [[3, .75], [99, .55]]), 1.3,
      fromSun <= 1.5 ? 'Dawn/dusk feeding window' : night ? 'Night (kob, sharks active)' : 'Bright midday');

  if (prev3?.pressure != null && hour.pressure != null) {
    final d = hour.pressure! - prev3!.pressure!;
    final v = d < -3 ? .65 : d < -.6 ? 1.0 : d <= .8 ? .85 : d <= 2 ? .7 : .55;
    add('pressure', 'Pressure', v, 1, '${hour.pressure!.round()} hPa (${d > 0 ? '+' : ''}${d.toStringAsFixed(1)} / 3 h)');
  }
  if (habitat != 'freshwater') {
    add('moon', 'Moon', moon.distToSyzygy < 3 ? 1 : moon.distToSyzygy > 5.5 ? .7 : .85, .8, '${moon.name} · ${moon.tideType}');
  }
  if (hour.cloud != null) add('cloud', 'Cloud', _band(hour.cloud!, [[20, .75], [70, 1], [100, .9]]), .5, '${hour.cloud!.round()}% cover');
  if (hour.sst != null) {
    add('sst', 'Water temp', _band(hour.sst!, [[12, .45], [15, .75], [23, 1], [27, .85], [99, .7]]), .8, '${hour.sst!.toStringAsFixed(1)} °C');
  }

  if (hour.sst != null && prev24?.sst != null && habitat != 'freshwater') {
    final d = hour.sst! - prev24!.sst!;
    add('ssttrend', 'Temp trend', d <= -2.5 ? .05 : d <= -1.2 ? .35 : d <= -.6 ? .7 : 1, 1.4, '${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)}° in 24 h');
    if (d <= -2.5) warnings.add('Water dropped ${(-d).toStringAsFixed(1)}° in a day: expect fish to go quiet');
  }
  if (rain48 != null && habitat == 'estuary') {
    add('river', 'River colour', _band(rain48, [[2, .8], [20, 1], [40, .6], [999, .25]]), .8, '${rain48.round()} mm rain in 48 h');
    if (rain48 > 40) warnings.add('Heavy recent rain: river may be in flood and full of debris');
  }
  if (habitat != 'freshwater' || solunar != null) {
    add('solunar', 'Solunar', solunar == null ? .6 : solunar.major ? 1 : .85, .4, solunar == null ? 'Between feeding periods' : solunar.label);
  }

  // No tide, swell or water-temperature data inland: pull towards average so dams don't outrank the coast by default.
  if (habitat == 'freshwater') add('signals', 'Data', .72, 4, 'Fewer signals for fresh water');

  final totalW = f.fold<double>(0, (s, x) => s + x.weight);
  // Power curve spreads the scale so only genuinely aligned conditions reach 80+.
  var score = math.pow(f.fold<double>(0, (s, x) => s + x.value * x.weight) / totalW, 1.5) * 100;
  // Safety caps: no amount of good tide makes a gale fishable.
  final worst = f.where((x) => x.key == 'wind' || x.key == 'waves').map((x) => x.value).fold<double>(1, math.min);
  if (worst < .2) {
    score = math.min(score, 25);
  } else if (worst < .4) {
    score = math.min(score, 50);
  }
  final s = score.round().clamp(0, 100);
  return Score(s, scoreLabel(s), f, warnings);
}

class ScoredHour {
  final Hour h;
  final TideState? tide;
  final Score s;
  ScoredHour(this.h, this.tide, this.s);
}

class DaySummary {
  final Day day;
  final List<ScoredHour> hours;
  final ({DateTime start, DateTime end, double avg})? window;
  final int score;
  final List<TideEvent> tides;
  final Moon moon;
  final ScoredHour? best;
  DaySummary(this.day, this.hours, this.window, this.score, this.tides, this.moon, this.best);
}

class Series {
  final List<ScoredHour> hours;
  final List<DaySummary> days;
  final List<TideEvent> extremes;
  Series(this.hours, this.days, this.extremes);

  int nowIndex() {
    final now = DateTime.now();
    final i = hours.indexWhere((x) => x.h.time.isAfter(now));
    return i <= 0 ? 0 : i - 1;
  }
}

/// Score every forecast hour for a habitat, plus per-day summary with the best 3-hour window.
Series scoreSeries(Conditions c, String habitat) {
  final ext = habitat != 'freshwater' ? tideExtremes(c.hours) : <TideEvent>[];
  final southCoast = c.lat < -32 && c.lng > 20 && c.lng < 29;
  final solunar = c.hours.isEmpty ? <MoonEvent>[] : moonEvents(c.hours.first.time, c.hours.last.time, c.lat, c.lng);
  final dayBy = {for (final d in c.days) d.key: d};
  final scored = <ScoredHour>[];
  for (var i = 0; i < c.hours.length; i++) {
    final h = c.hours[i];
    if (h.wind == null) continue; // Beyond this model's range.
    final tide = ext.isEmpty || h.seaLevel == null ? null : tideAt(ext, h.time);
    final rain48 = i < 47 ? null : c.hours.sublist(i - 47, i + 1).fold<double>(0, (s, x) => s + (x.precip ?? 0));
    MoonEvent? feeding;
    for (final e in solunar) {
      if (e.time.difference(h.time).inMinutes.abs() <= (e.major ? 60 : 30)) feeding = e;
    }
    scored.add(ScoredHour(h, tide, scoreHour(
      hour: h, prev3: i >= 3 ? c.hours[i - 3] : null, prev24: i >= 24 ? c.hours[i - 24] : null, rain48: rain48, solunar: feeding,
      southCoast: southCoast, tide: tide, moon: moonPhase(h.time), day: dayBy[h.dayKey], habitat: habitat)));
  }
  final days = <DaySummary>[];
  final midnight = DateTime.now();
  final today = DateTime(midnight.year, midnight.month, midnight.day);
  // Past days are only fetched for trends. Keep them when the whole series is old (tests, stale cache).
  final live = c.days.any((d) => !d.date.isBefore(today));
  for (final d in c.days) {
    if (live && d.date.isBefore(today)) continue;
    final hrs = scored.where((x) => x.h.dayKey == d.key).toList();
    if (hrs.length < 12) continue;
    final awake = hrs.where((x) => x.h.time.hour >= 4 && x.h.time.hour <= 21).toList();
    ScoredHour? best;
    for (final x in awake) {
      if (best == null || x.s.score > best.s.score) best = x;
    }
    ({DateTime start, DateTime end, double avg})? win;
    for (var i = 0; i + 2 < awake.length; i++) {
      final avg = (awake[i].s.score + awake[i + 1].s.score + awake[i + 2].s.score) / 3;
      if (win == null || avg > win.avg) win = (start: awake[i].h.time, end: awake[i + 2].h.time.add(const Duration(hours: 1)), avg: avg);
    }
    final tides = ext.where((e) => hrs.isNotEmpty && !e.time.isBefore(hrs.first.h.time) && e.time.isBefore(hrs.last.h.time.add(const Duration(hours: 1)))).toList();
    days.add(DaySummary(d, hrs, win, win?.avg.round() ?? best?.s.score ?? 0, tides, moonPhase(d.date), best));
  }
  return Series(scored, days, ext);
}
