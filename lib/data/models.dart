import 'package:latlong2/latlong.dart';

import '../services/tide_model.dart';

class Spot {
  final String id, name, habitat, source;
  final double lat, lng;
  final String? note;
  final bool custom;
  const Spot({required this.id, required this.name, required this.habitat, required this.lat, required this.lng, this.source = 'ReelCast pick', this.note, this.custom = false});

  LatLng get pos => LatLng(lat, lng);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'habitat': habitat, 'lat': lat, 'lng': lng, 'note': note};
  factory Spot.fromJson(Map<String, dynamic> j) => Spot(
      id: j['id'], name: j['name'] ?? 'My spot', habitat: j['habitat'] ?? 'mixed', lat: (j['lat'] as num).toDouble(),
      lng: (j['lng'] as num).toDouble(), note: j['note'], source: 'My spot', custom: true);
}

/// One forecast hour (weather + marine merged).
class Hour {
  final DateTime time; // device-local DateTime of the instant
  final String dayKey; // yyyy-mm-dd in the spot's own timezone
  final double? temp, precip, cloud, pressure, wind, windDir, gust, uv, wave, waveDir, wavePeriod, sst, seaLevel;
  final int? precipProb, code;
  final bool isDay;
  Hour({required this.time, required this.dayKey, this.temp, this.precip, this.cloud, this.pressure, this.wind, this.windDir, this.gust, this.uv,
      this.wave, this.waveDir, this.wavePeriod, this.sst, this.seaLevel, this.precipProb, this.code, this.isDay = true});
}

class Day {
  final String key;
  final DateTime date, sunrise, sunset;
  final double? uvMax, precipSum, windMax, gustMax, tMax, tMin;
  Day({required this.key, required this.date, required this.sunrise, required this.sunset, this.uvMax, this.precipSum, this.windMax, this.gustMax, this.tMax, this.tMin});
}

class Conditions {
  final List<Hour> hours;
  final List<Day> days;
  final bool hasMarine;
  final String timezone, model;
  final double lat, lng;
  Conditions(this.hours, this.days, this.hasMarine, this.timezone, this.model, {this.lat = -33.98, this.lng = 25.6});

  static double? _d(List? l, int i) => (l == null || i >= l.length || l[i] == null) ? null : (l[i] as num).toDouble();

  factory Conditions.fromJson(Map<String, dynamic> w, Map<String, dynamic>? m, String model) {
    final off = (w['utc_offset_seconds'] as num).toInt();
    String key(int unix) {
      final d = DateTime.fromMillisecondsSinceEpoch((unix + off) * 1000, isUtc: true);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    final h = w['hourly'] as Map<String, dynamic>;
    final times = (h['time'] as List).cast<num>();
    final mh = m?['hourly'] as Map<String, dynamic>?;
    final mIdx = <int, int>{};
    if (mh != null) {
      final mt = (mh['time'] as List).cast<num>();
      for (var i = 0; i < mt.length; i++) {
        mIdx[mt[i].toInt()] = i;
      }
    }
    final hasMarine = mh != null && (mh['wave_height'] as List?)?.any((v) => v != null) == true;
    final tide = mh == null
        ? List<double?>.filled(times.length, null)
        : tideHeights(
            [for (final t in mh['time'] as List) (t as num).toInt()],
            [for (final v in (mh['sea_level_height_msl'] as List?) ?? const []) (v as num?)?.toDouble()],
            [for (final t in times) t.toInt()],
          );
    final hours = <Hour>[];
    for (var i = 0; i < times.length; i++) {
      final t = times[i].toInt();
      final j = mIdx[t];
      double? mv(String k) => (!hasMarine || j == null) ? null : _d(mh[k] as List?, j);
      hours.add(Hour(
        time: DateTime.fromMillisecondsSinceEpoch(t * 1000),
        dayKey: key(t),
        temp: _d(h['temperature_2m'], i), precip: _d(h['precipitation'], i), cloud: _d(h['cloud_cover'], i),
        pressure: _d(h['pressure_msl'], i), wind: _d(h['wind_speed_10m'], i), windDir: _d(h['wind_direction_10m'], i),
        gust: _d(h['wind_gusts_10m'], i), uv: _d(h['uv_index'], i), precipProb: _d(h['precipitation_probability'], i)?.round(),
        code: _d(h['weather_code'], i)?.round(), isDay: (_d(h['is_day'], i) ?? 1) > 0,
        wave: mv('wave_height'), waveDir: mv('wave_direction'), wavePeriod: mv('wave_period'), sst: mv('sea_surface_temperature'),
        seaLevel: tide[i],
      ));
    }
    final d = w['daily'] as Map<String, dynamic>;
    final dt = (d['time'] as List).cast<num>();
    final days = <Day>[
      for (var i = 0; i < dt.length; i++)
        Day(
          key: key(dt[i].toInt()),
          date: DateTime.fromMillisecondsSinceEpoch(dt[i].toInt() * 1000 + 12 * 3600 * 1000),
          sunrise: DateTime.fromMillisecondsSinceEpoch(((d['sunrise'] as List)[i] as num).toInt() * 1000),
          sunset: DateTime.fromMillisecondsSinceEpoch(((d['sunset'] as List)[i] as num).toInt() * 1000),
          uvMax: _d(d['uv_index_max'], i), precipSum: _d(d['precipitation_sum'], i), windMax: _d(d['wind_speed_10m_max'], i),
          gustMax: _d(d['wind_gusts_10m_max'], i), tMax: _d(d['temperature_2m_max'], i), tMin: _d(d['temperature_2m_min'], i),
        ),
    ];
    return Conditions(hours, days, hasMarine, (w['timezone'] ?? '').toString(), model,
        lat: (w['latitude'] as num?)?.toDouble() ?? -33.98, lng: (w['longitude'] as num?)?.toDouble() ?? 25.6);
  }
}
