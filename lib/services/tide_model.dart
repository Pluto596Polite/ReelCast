// Turns Open-Meteo's hourly sea level into usable tides.
//
// 1. Timing: the source values are hourly means centred on the half hour, so tides read ~26 min
//    early against published Port Elizabeth tables. Sampling 30 min later corrects that.
// 2. Range: the source stops after ~10 days. Later hours are predicted from the main tidal
//    constituents fitted to the observed part.
// 3. Datum: heights are given above the lowest low tide in the series, so 0 = lowest.
import 'dart:math' as math;

const _periodsH = [12.4206, 12.0, 12.6583, 23.9345, 25.8193]; // M2, S2, N2, K1, O1
const _minFitHours = 240;

/// Sea level (m above the lowest low) for each target unix time, or null where unknown.
List<double?> tideHeights(List<int> srcTimes, List<double?> srcLevels, List<int> targets) {
  final raw = <int, double>{
    for (var i = 0; i < srcTimes.length && i < srcLevels.length; i++)
      if (srcLevels[i] != null) srcTimes[i]: srcLevels[i]!,
  };
  if (raw.isEmpty) return List.filled(targets.length, null);
  final last = raw.keys.reduce(math.max);
  final predict = raw.length >= _minFitHours ? _fit(raw, last) : null;

  final out = <double?>[
    for (final t in targets)
      if (raw[t - 3600] != null && raw[t] != null) (raw[t - 3600]! + raw[t]!) / 2
      else if (t >= last && predict != null) predict(t - 1800)
      else null,
  ];
  final known = out.whereType<double>();
  if (known.isEmpty) return out;
  final low = known.reduce(math.min);
  return [for (final v in out) v == null ? null : v - low];
}

double Function(int unix) _fit(Map<int, double> raw, int last) {
  final t0 = raw.keys.reduce(math.min);
  List<double> row(int t) {
    final h = (t - t0) / 3600;
    return [1, for (final p in _periodsH) ...[math.cos(2 * math.pi * h / p), math.sin(2 * math.pi * h / p)]];
  }

  const n = 1 + 2 * 5;
  final a = List.generate(n, (_) => List.filled(n + 1, 0.0));
  raw.forEach((t, v) {
    final r = row(t);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        a[i][j] += r[i] * r[j];
      }
      a[i][n] += r[i] * v;
    }
  });
  final c = _solve(a);
  double model(int t) {
    final r = row(t);
    var s = 0.0;
    for (var i = 0; i < n; i++) {
      s += r[i] * c[i];
    }
    return s;
  }

  // Anchor to the latest two days so the join has no step.
  final recent = raw.entries.where((e) => e.key > last - 48 * 3600);
  final bias = recent.fold<double>(0, (s, e) => s + e.value - model(e.key)) / recent.length;
  return (t) => model(t) + bias;
}

/// Gauss-Jordan elimination on an augmented matrix.
List<double> _solve(List<List<double>> a) {
  final n = a.length;
  for (var i = 0; i < n; i++) {
    var p = i;
    for (var r = i + 1; r < n; r++) {
      if (a[r][i].abs() > a[p][i].abs()) p = r;
    }
    final tmp = a[i];
    a[i] = a[p];
    a[p] = tmp;
    for (var r = 0; r < n; r++) {
      if (r == i) continue;
      final f = a[r][i] / a[i][i];
      for (var k = i; k <= n; k++) {
        a[r][k] -= f * a[i][k];
      }
    }
  }
  return [for (var i = 0; i < n; i++) a[i][n] / a[i][i]];
}
