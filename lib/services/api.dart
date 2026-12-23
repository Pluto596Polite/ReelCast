// External data: Open-Meteo (weather models + marine/tide), OpenStreetMap Overpass (spots),
// Nominatim (place search). All free and keyless.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../data/models.dart';

class Api {
  Api._();
  static final instance = Api._();
  final _client = http.Client();
  final _inFlight = <String, Future<dynamic>>{};
  static const _maxStale = Duration(hours: 24);

  /// Cached GET/POST. Shares identical requests, and serves data up to a day old when offline.
  Future<dynamic> _getJson(Uri url, {Duration ttl = const Duration(minutes: 30), String? body}) {
    final key = 'cache:${url.toString().hashCode}:${body?.hashCode ?? 0}';
    return _inFlight[key] ??= _load(key, url, ttl, body).whenComplete(() {
      _inFlight.remove(key); // Block body: returning the removed future would make it await itself.
    });
  }

  Future<dynamic> _load(String key, Uri url, Duration ttl, String? body) async {
    final prefs = await SharedPreferences.getInstance();
    final hit = prefs.getString(key);
    final cached = hit == null ? null : jsonDecode(hit) as Map<String, dynamic>;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (cached != null && now < (cached['exp'] as int)) return cached['val'];
    try {
      return await _download(key, url, ttl, body, prefs);
    } catch (_) {
      if (cached != null && now < (cached['exp'] as int) + _maxStale.inMilliseconds) return cached['val'];
      rethrow;
    }
  }

  Future<dynamic> _download(String key, Uri url, Duration ttl, String? body, SharedPreferences prefs) async {
    final headers = {'User-Agent': userAgent, 'Accept': 'application/json'};
    final res = body == null
        ? await _client.get(url, headers: headers).timeout(const Duration(seconds: 25))
        : await _client.post(url, headers: {...headers, 'Content-Type': 'application/x-www-form-urlencoded'}, body: {'data': body}).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final val = jsonDecode(utf8.decode(res.bodyBytes));
    prefs.setString(key, jsonEncode({'exp': DateTime.now().add(ttl).millisecondsSinceEpoch, 'val': val}));
    return val;
  }

  static double _r2(double x) => (x * 50).round() / 50; // ~2 km grid: nearby spots share a cache entry

  static const _hourly = [
    'temperature_2m', 'precipitation', 'precipitation_probability', 'weather_code', 'cloud_cover', 'pressure_msl',
    'wind_speed_10m', 'wind_direction_10m', 'wind_gusts_10m', 'uv_index', 'is_day',
  ];
  static const _daily = ['sunrise', 'sunset', 'uv_index_max', 'precipitation_sum', 'wind_speed_10m_max', 'wind_gusts_10m_max', 'temperature_2m_max', 'temperature_2m_min'];
  static const _marine = ['wave_height', 'wave_direction', 'wave_period', 'sea_surface_temperature', 'sea_level_height_msl'];

  Future<Conditions> conditions(LatLng p, {String model = 'best_match'}) async {
    final la = _r2(p.latitude), lo = _r2(p.longitude);
    final w = Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=$la&longitude=$lo&hourly=${_hourly.join(',')}'
        '&daily=${_daily.join(',')}&models=$model&wind_speed_unit=kmh&timezone=auto&timeformat=unixtime&forecast_days=$forecastDays&past_days=2');
    final m = Uri.parse('https://marine-api.open-meteo.com/v1/marine?latitude=$la&longitude=$lo&hourly=${_marine.join(',')}'
        '&timezone=auto&timeformat=unixtime&forecast_days=$forecastDays&past_days=14&cell_selection=sea');
    final results = await Future.wait([_getJson(w), _getJson(m).catchError((_) => null)]);
    return Conditions.fromJson(results[0] as Map<String, dynamic>, results[1] as Map<String, dynamic>?, model);
  }

  static String _habitatOf(Map<String, dynamic> t) {
    final name = (t['name'] ?? '').toString();
    if (t['man_made'] == 'pier' || t['man_made'] == 'jetty') return 'pier';
    if (t['man_made'] == 'breakwater' || t['man_made'] == 'groyne') return 'harbour';
    if (t['natural'] == 'beach') return (t['surface'] == 'rock' || t['surface'] == 'stone') ? 'rock' : 'surf';
    if (t['natural'] == 'cape' || t['natural'] == 'rock' || t['natural'] == 'reef') return 'rock';
    if (t['water'] == 'river' || t['water'] == 'lagoon' || RegExp('estuar|lagoon', caseSensitive: false).hasMatch(name)) return 'estuary';
    if (['lake', 'reservoir', 'pond'].contains(t['water']) || t['landuse'] == 'reservoir' || t['natural'] == 'water') return 'freshwater';
    if (t['leisure'] == 'slipway') return 'harbour';
    return 'mixed';
  }

  /// Fishing-relevant places around a point from OpenStreetMap.
  Future<List<Spot>> osmSpots(LatLng p) async {
    final la = _r2(p.latitude), lo = _r2(p.longitude);
    final a = '(around:$spotSearchRadiusM,$la,$lo)';
    final q = '[out:json][timeout:25];('
        'nwr["leisure"="fishing"]$a;nwr["fishing"~"yes|designated"]$a;'
        'nwr["man_made"~"^(pier|breakwater|jetty|groyne)\$"]$a;nwr["leisure"="slipway"]$a;'
        'nwr["natural"="beach"]["name"]$a;nwr["natural"="cape"]["name"]$a;'
        'nwr["water"~"^(lake|reservoir|lagoon)\$"]["name"]$a;nwr["landuse"="reservoir"]["name"]$a;'
        ');out center tags 300;';
    final json = await _getJson(Uri.parse('https://overpass-api.de/api/interpreter'), ttl: const Duration(days: 7), body: q);
    final seen = <String>{};
    final out = <Spot>[];
    for (final e in (json['elements'] as List)) {
      final t = Map<String, dynamic>.from(e['tags'] ?? {});
      final lat = (e['lat'] ?? e['center']?['lat']) as num?;
      final lon = (e['lon'] ?? e['center']?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final hab = _habitatOf(t);
      final name = (t['name'] ?? t['name:en'] ??
              {'pier': 'Pier', 'harbour': 'Breakwater', 'surf': 'Beach', 'freshwater': 'Fishing water'}[hab] ?? 'Fishing spot')
          .toString();
      final key = '$name${(lat * 200).round()}';
      if (!seen.add(key)) continue;
      out.add(Spot(id: 'osm-${e['type']}-${e['id']}', name: name, habitat: hab, lat: lat.toDouble(), lng: lon.toDouble(), source: 'OpenStreetMap'));
    }
    return out;
  }

  Future<List<({String name, LatLng pos})>> searchPlaces(String q) async {
    if (q.trim().length < 3) return [];
    final json = await _getJson(Uri.parse('https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&q=${Uri.encodeQueryComponent(q)}'),
        ttl: const Duration(days: 1));
    return [for (final p in json as List) (name: p['display_name'].toString(), pos: LatLng(double.parse(p['lat']), double.parse(p['lon'])))];
  }

  Future<String?> countryCode(LatLng p) async {
    try {
      final j = await _getJson(
          Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=5&lat=${_r2(p.latitude)}&lon=${_r2(p.longitude)}'),
          ttl: const Duration(days: 30));
      return j['address']?['country_code']?.toString();
    } catch (_) {
      return null;
    }
  }
}
