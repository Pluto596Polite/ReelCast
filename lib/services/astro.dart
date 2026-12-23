// Moon position (low-precision, ~minutes accuracy) for solunar feeding periods.
import 'dart:math' as math;

const _rad = math.pi / 180;

/// Moon altitude in radians above the horizon.
double moonAltitude(DateTime t, double lat, double lng) {
  final d = t.millisecondsSinceEpoch / 86400000 - 0.5 + 2440588 - 2451545;
  final l0 = _rad * (218.316 + 13.176396 * d);
  final m = _rad * (134.963 + 13.064993 * d);
  final f = _rad * (93.272 + 13.229350 * d);
  final l = l0 + _rad * 6.289 * math.sin(m), b = _rad * 5.128 * math.sin(f);
  const e = _rad * 23.4397;
  final ra = math.atan2(math.sin(l) * math.cos(e) - math.tan(b) * math.sin(e), math.cos(l));
  final dec = math.asin(math.sin(b) * math.cos(e) + math.cos(b) * math.sin(e) * math.sin(l));
  final h = _rad * (280.16 + 360.9856235 * d) + _rad * lng - ra;
  final phi = _rad * lat;
  return math.asin(math.sin(phi) * math.sin(dec) + math.cos(phi) * math.cos(dec) * math.cos(h));
}

/// A solunar event: major = moon overhead/underfoot, minor = moonrise/moonset.
class MoonEvent {
  final DateTime time;
  final bool major;
  final String label;
  const MoonEvent(this.time, this.major, this.label);
}

final _cache = <String, List<MoonEvent>>{};

List<MoonEvent> moonEvents(DateTime from, DateTime to, double lat, double lng) {
  final key = '${from.millisecondsSinceEpoch}|${to.millisecondsSinceEpoch}|${lat.toStringAsFixed(1)}|${lng.toStringAsFixed(1)}';
  final hit = _cache[key];
  if (hit != null) return hit;
  const step = Duration(minutes: 10);
  final out = <MoonEvent>[];
  var a = moonAltitude(from.subtract(step), lat, lng), b = moonAltitude(from, lat, lng);
  for (var t = from; t.isBefore(to); t = t.add(step)) {
    final c = moonAltitude(t.add(step), lat, lng);
    if (b > a && b >= c) out.add(MoonEvent(t, true, 'Moon overhead'));
    if (b < a && b <= c) out.add(MoonEvent(t, true, 'Moon underfoot'));
    if (b < 0 && c >= 0) out.add(MoonEvent(t, false, 'Moonrise'));
    if (b >= 0 && c < 0) out.add(MoonEvent(t, false, 'Moonset'));
    a = b;
    b = c;
  }
  if (_cache.length > 40) _cache.clear();
  return _cache[key] = out;
}
