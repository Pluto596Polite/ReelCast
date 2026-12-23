// Shared app state: map area, spots, selection, area forecast.
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/config.dart';
import '../core/util.dart';
import '../data/models.dart';
import '../data/seed_spots.dart';
import 'api.dart';
import 'conditions.dart';
import 'store.dart';

class AppState extends ChangeNotifier {
  AppState._() {
    Store.instance.addListener(_mergeMine);
  }
  static final instance = AppState._();

  LatLng center = defaultCenter;
  LatLng? userPos;
  LatLng? _lastLoad;
  List<Spot> _area = [];
  List<Spot> spots = [];
  Spot? selected;
  String country = 'za';
  Conditions? areaCond;
  final Map<String, Series> _series = {};
  String status = '';
  bool loading = false;
  int tab = 0;

  void goTab(int i) {
    tab = i;
    notifyListeners();
  }

  void select(Spot? s) {
    selected = s;
    notifyListeners();
  }

  Series? seriesFor(String habitat) {
    final c = areaCond;
    if (c == null) return null;
    return _series.putIfAbsent(habitat, () => scoreSeries(c, habitat));
  }

  Future<LatLng?> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(timeLimit: Duration(seconds: 10)));
      userPos = LatLng(pos.latitude, pos.longitude);
      notifyListeners();
      return userPos;
    } catch (_) {
      return null;
    }
  }

  Future<void> maybeReload(LatLng c) async {
    if (_lastLoad == null || haversineKm(_lastLoad!, c) > 12) await reload(c);
  }

  Future<void> reload(LatLng c) async {
    center = c;
    _lastLoad = c;
    loading = true;
    status = 'Finding fishing spots…';
    // Local picks show at once; OpenStreetMap can take up to 30 s.
    final seeds = seedSpots.where((s) => haversineKm(s.pos, c) < 110).toList();
    _area = seeds;
    _mergeMine();
    final api = Api.instance;
    final results = await Future.wait<Object?>([
      api.osmSpots(c).then<Object?>((v) => v).catchError((_) => null),
      api.conditions(c, model: Store.instance.settings['model'] as String).then<Object?>((v) => v).catchError((_) => null),
      api.countryCode(c),
    ]);
    final osm = results[0] as List<Spot>?;
    areaCond = results[1] as Conditions?;
    _series.clear();
    country = (results[2] as String?) ?? 'za';
    final merged = <Spot>[...seeds];
    for (final s in osm ?? <Spot>[]) {
      if (!merged.any((m) => haversineKm(m.pos, s.pos) < .35)) merged.add(s);
    }
    _area = merged;
    _mergeMine(notify: false);
    loading = false;
    status = osm == null
        ? 'Map data busy — showing saved & local spots'
        : areaCond == null
            ? 'Weather unavailable — check connection'
            : '${spots.length} spots nearby';
    notifyListeners();
  }

  void _mergeMine({bool notify = true}) {
    final mine = Store.instance.list('spots').map(Spot.fromJson).toList();
    spots = [...mine, ..._area.where((s) => !mine.any((m) => haversineKm(m.pos, s.pos) < .05))];
    if (notify) notifyListeners();
  }

  void refreshModel() {
    _lastLoad = null;
    reload(center);
  }
}
