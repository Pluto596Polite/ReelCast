import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

const _compass = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
String compass(num? deg) => deg == null ? '–' : _compass[(deg / 22.5).round() % 16];

double haversineKm(LatLng a, LatLng b) {
  const r = 6371.0, toR = math.pi / 180;
  final dLat = (b.latitude - a.latitude) * toR, dLng = (b.longitude - a.longitude) * toR;
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.latitude * toR) * math.cos(b.latitude * toR) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

String two(int n) => n.toString().padLeft(2, '0');
String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String fmtDay(DateTime d) => '${weekdays[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
String fmtDate(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
String fmtDuration(Duration d) {
  final m = d.inMinutes.clamp(0, 99999);
  return m < 60 ? '$m min' : '${m ~/ 60} h ${two(m % 60)}';
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36) + math.Random().nextInt(1 << 30).toRadixString(36);
double clampD(double x, double a, double b) => x < a ? a : (x > b ? b : x);
