import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/util.dart';
import '../data/models.dart';
import '../data/protected.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/store.dart';
import 'dialogs.dart';
import 'map_style.dart';
import 'spot_details.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/map_pin.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

// Structure weight: rocky gullies, river mouths and pier pylons concentrate fish.
const _structure = {'rock': 1.0, 'estuary': 1.0, 'pier': .95, 'harbour': .85, 'surf': .8, 'freshwater': .9, 'mixed': .75};

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  final st = AppState.instance;
  bool _heat = false, _bare = false; // _bare: only the map and pins
  double _zoom = defaultZoom, _rotation = 0;
  final _store = Store.instance;
  double _heatOffset = 0;
  Timer? _debounce;
  final _search = TextEditingController();
  List<({String name, LatLng pos, Spot? spot})> _results = [];

  @override
  void initState() {
    super.initState();
    st.reload(defaultCenter);
    st.locate().then((p) {
      if (p != null && mounted) {
        _map.move(p, 12);
        st.reload(p);
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onMove(MapCamera cam) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => st.maybeReload(cam.center));
  }

  Future<void> _doSearch(String q) async {
    final local = st.spots.where((s) => s.name.toLowerCase().contains(q.toLowerCase())).take(4).map((s) => (name: s.name, pos: s.pos, spot: s as Spot?));
    List<({String name, LatLng pos})> places = [];
    try {
      places = await Api.instance.searchPlaces(q);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _results = q.length < 2 ? [] : [...local, ...places.map((p) => (name: p.name, pos: p.pos, spot: null as Spot?))]);
  }

  List<CircleMarker> _heatCircles() {
    final out = <CircleMarker>[];
    for (final spot in st.spots) {
      if (noFishingReason(spot) != null) continue;
      final ser = st.seriesFor(spot.habitat);
      if (ser == null) continue;
      final i = math.min(ser.hours.length - 1, ser.nowIndex() + _heatOffset.round());
      final w = math.pow(ser.hours[i].s.score / 100, 1.6) * _structure[spot.habitat]!;
      final c = _heatColor(w.toDouble());
      final seed = spot.id.codeUnits.fold<int>(0, (a, b) => a + b);
      out.add(CircleMarker(point: spot.pos, radius: 520, useRadiusInMeter: true, color: c.withValues(alpha: .16)));
      for (var k = 0; k < 6; k++) {
        final ang = (seed * 13 + k * 137.5) * math.pi / 180;
        final rad = .0008 + ((k * 7919 + seed) % 100) / 100 * .0026;
        out.add(CircleMarker(
          point: LatLng(spot.lat + math.sin(ang) * rad, spot.lng + math.cos(ang) * rad * 1.2),
          radius: 190 + (k % 3) * 60, useRadiusInMeter: true, color: c.withValues(alpha: .22),
        ));
      }
      out.add(CircleMarker(point: spot.pos, radius: 170, useRadiusInMeter: true, color: c.withValues(alpha: .45)));
    }
    return out;
  }

  static Color _heatColor(double w) {
    const stops = [(0.0, Color(0xFF2B6CB0)), (.3, Color(0xFF38B2AC)), (.55, Color(0xFFECC94B)), (.75, Color(0xFFED8936)), (1.0, Color(0xFFE53E3E))];
    for (var i = 1; i < stops.length; i++) {
      if (w <= stops[i].$1) {
        final t = (w - stops[i - 1].$1) / (stops[i].$1 - stops[i - 1].$1);
        return Color.lerp(stops[i - 1].$2, stops[i].$2, t)!;
      }
    }
    return stops.last.$2;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([st, _store]),
      builder: (context, _) {
        final style = resolveMapStyle(_store.settings['mapStyle'] as String, Theme.of(context).brightness);
        final wide = context.wide;
        final sel = st.selected;
        final map = Stack(children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: defaultCenter,
              initialZoom: defaultZoom,
              minZoom: 4, maxZoom: 19,
              onPositionChanged: (cam, gesture) {
                if (gesture) _onMove(cam);
                // Regroup pins in half-zoom steps, not on every frame.
                final z = (cam.zoom * 2).round() / 2;
                if (z != _zoom || (cam.rotation - _rotation).abs() > 1) setState(() { _zoom = z; _rotation = cam.rotation; });
              },
              onLongPress: (_, p) => addSpotDialog(context, p),
              onTap: (_, _) {
                // One step at a time: close results, then the spot, then toggle the controls.
                if (_results.isNotEmpty) {
                  setState(() => _results = []);
                } else if (st.selected != null) {
                  st.select(null);
                } else {
                  setState(() => _bare = !_bare);
                }
              },
            ),
            children: [
              ...style.layers(context),
              if (_store.settings['seaMarks'] == true) seaMarksLayer(),
              PolygonLayer(polygons: [
                for (final z in noFishingAreas)
                  Polygon(
                    points: z.outline, color: const Color(0x33D93A3F), borderColor: const Color(0xFFD93A3F), borderStrokeWidth: 2,
                    pattern: StrokePattern.dashed(segments: const [10, 6]),
                  ),
              ]),
              if (_heat) CircleLayer(circles: _heatCircles()),
              MarkerLayer(markers: [
                ..._spotMarkers(sel),
                if (st.userPos != null)
                  Marker(point: st.userPos!, width: 20, height: 20, child: Container(decoration: BoxDecoration(color: const Color(0xFF2F80ED), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)))),
              ]),
              Scalebar(
                alignment: Alignment.bottomRight, padding: const EdgeInsets.only(right: 14, bottom: 10), length: ScalebarLength.s,
                lineColor: style.darkTiles ? Colors.white : const Color(0xFF0A1B38), textStyle: TextStyle(fontSize: 13, color: style.darkTiles ? Colors.white : const Color(0xFF0A1B38)),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 330), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: context.cs.surface.withValues(alpha: .7),
                  child: Text('Map: ${style.credit}', style: const TextStyle(fontSize: 10)),
                ),
              ),
            ],
          ),
          // Search
          if (!_bare) Positioned(
            top: 12, left: 12, right: 76,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Material(
                  elevation: 3, borderRadius: BorderRadius.circular(24),
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search a place or spot…', prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      filled: true, fillColor: context.cs.surface,
                    ),
                    onChanged: (q) { _debounce?.cancel(); _debounce = Timer(const Duration(milliseconds: 450), () => _doSearch(q)); },
                  ),
                ),
                if (_results.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.only(top: 6), elevation: 4,
                    child: Column(children: [
                      for (final r in _results)
                        ListTile(
                          dense: true,
                          leading: Icon(r.spot != null ? Icons.phishing : Icons.place_outlined),
                          title: Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            setState(() { _results = []; _search.clear(); });
                            FocusScope.of(context).unfocus();
                            _map.move(r.pos, r.spot != null ? 15 : 12);
                            st.reload(r.pos);
                            if (r.spot != null) st.select(r.spot);
                          },
                        ),
                    ]),
                  ),
              ]),
            ),
          ),
          // Tools
          Positioned(
            top: 12, right: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (_bare)
                _ToolGroup([_Tool(icon: Icons.visibility_outlined, tip: 'Show controls', onTap: () => setState(() => _bare = false))])
              else ...[
                _ToolGroup([
                  _Tool(icon: Icons.layers_outlined, tip: 'Map style and layers', onTap: () => _showLayers(context)),
                  _Tool(icon: Icons.my_location, tip: 'My location', onTap: () async {
                    final p = await st.locate();
                    if (p != null) { _map.move(p, 13); st.reload(p); } else if (context.mounted) { context.toast('Location unavailable. Check permission.'); }
                  }),
                  _Tool(icon: Icons.add_location_alt_outlined, tip: 'Add spot here', onTap: () => addSpotDialog(context, _map.camera.center)),
                  _Tool(icon: Icons.visibility_off_outlined, tip: 'Hide controls', onTap: () => setState(() => _bare = true)),
                ]),
                if (_rotation.abs() > 1 || wide) const SizedBox(height: 10),
                if (_rotation.abs() > 1 || wide)
                  _ToolGroup([
                    if (_rotation.abs() > 1) _Tool(icon: Icons.explore_outlined, tip: 'Face north', onTap: () { _map.rotate(0); setState(() => _rotation = 0); }),
                    if (wide) _Tool(icon: Icons.add, tip: 'Zoom in', onTap: () => _map.move(_map.camera.center, _map.camera.zoom + 1)),
                    if (wide) _Tool(icon: Icons.remove, tip: 'Zoom out', onTap: () => _map.move(_map.camera.center, _map.camera.zoom - 1)),
                  ]),
              ],
            ]),
          ),
          if (_bare) const SizedBox()
          else if (_heat) Positioned(left: 12, right: 76, top: 72, child: _heatBar())
          else if (_results.isEmpty && _store.settings['weatherStrip'] == true) Positioned(left: 12, right: 76, top: 72, child: Align(alignment: Alignment.topLeft, child: _nowStrip())),
          if (!_bare && sel == null && (st.loading || st.status.isNotEmpty))
            Positioned(
              bottom: 24, left: 0, right: 0,
              child: Center(child: _StatusChip(text: st.status, loading: st.loading)),
            ),
        ]);

        if (wide) {
          return Row(children: [
            Expanded(child: map),
            if (sel != null)
              SizedBox(width: 440, child: Material(elevation: 6, child: SpotDetails(spot: sel, onClose: () => st.select(null)))),
          ]);
        }
        return Stack(children: [
          map,
          if (sel != null)
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (n) {
                // Swiped down to the bottom: treat as closed.
                if (n.extent <= .09) WidgetsBinding.instance.addPostFrameCallback((_) => st.select(null));
                return false;
              },
              child: DraggableScrollableSheet(
                key: ValueKey(sel.id),
                initialChildSize: .4, minChildSize: .08, maxChildSize: .94, snap: true, snapSizes: const [.4],
                builder: (context, scroll) => DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                    boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, -4))],
                  ),
                  child: Material(
                    color: context.cs.surface,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                    clipBehavior: Clip.antiAlias,
                    child: SpotDetails(spot: sel, scroll: scroll, onClose: () => st.select(null)),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }

  /// Pins, with spots closer than a finger-width merged into one numbered marker.
  List<Marker> _spotMarkers(Spot? sel) {
    const gapPx = 44.0;
    final degPerPx = 360 / (256 * math.pow(2, _zoom));
    final groups = <List<Spot>>[];
    for (final s in st.spots) {
      final near = s.id == sel?.id ? null : groups.where((g) => g.first.id != sel?.id &&
          (g.first.lng - s.lng).abs() < gapPx * degPerPx && (g.first.lat - s.lat).abs() < gapPx * degPerPx * math.cos(s.lat * math.pi / 180)).firstOrNull;
      near == null || _zoom >= 14 ? groups.add([s]) : near.add(s);
    }
    final labels = _store.settings['spotLabels'] == true && _zoom >= 11.5;
    return [
      for (final g in groups)
        if (g.length > 1)
          Marker(
            point: LatLng(g.map((s) => s.lat).reduce((a, b) => a + b) / g.length, g.map((s) => s.lng).reduce((a, b) => a + b) / g.length), width: 46, height: 46, rotate: true,
            child: Semantics(
              button: true, label: '${g.length} spots',
              child: GestureDetector(
                onTap: () => _map.fitCamera(CameraFit.coordinates(coordinates: [for (final s in g) s.pos], padding: const EdgeInsets.all(90), maxZoom: 14.5)),
                child: ClusterPin(count: g.length, best: g.where((s) => noFishingReason(s) == null).map(_scoreNow).whereType<int>().fold<int?>(null, (a, b) => a == null || b > a ? b : a)),
              ),
            ),
          )
        else
          Marker(
            point: g.first.pos, width: SpotPin.width, height: SpotPin.height, rotate: true,
            // The tip sits 18 px above the box bottom, where the label starts.
            alignment: const Alignment(0, -1 + 2 * 18 / SpotPin.height),
            child: Semantics(
              button: true, label: g.first.name,
              child: GestureDetector(
                onTap: () { st.select(g.first); _map.move(g.first.pos, math.max(_map.camera.zoom, 12)); },
                child: SpotPin(
                  name: g.first.name, score: _scoreNow(g.first), closed: noFishingReason(g.first) != null, custom: g.first.custom,
                  selected: g.first.id == sel?.id, label: labels || g.first.id == sel?.id,
                ),
              ),
            ),
          ),
    ];
  }

  /// Conditions for the map area at a glance.
  Widget _nowStrip() {
    final ser = st.seriesFor('mixed');
    if (ser == null || ser.hours.isEmpty) return const SizedBox();
    final now = ser.hours[ser.nowIndex()], h = now.h;
    Widget item(Widget icon, String t) => Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 4), Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))]);
    return Material(
      elevation: 2, borderRadius: BorderRadius.circular(16), color: context.cs.surface,
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Row(spacing: 10, children: [
          item(WindArrow(h.windDir, size: 17), '${h.wind?.round() ?? '–'} km/h'),
          if (h.wave != null) item(const Icon(Icons.waves, size: 17, color: tideBlue), '${h.wave!.toStringAsFixed(1)} m'),
          if (h.sst != null) item(const Icon(Icons.thermostat, size: 17, color: Color(0xFFE5484D)), '${h.sst!.round()}°'),
          if (now.tide?.next case final n?) item(Icon(n.high ? Icons.arrow_upward : Icons.arrow_downward, size: 17, color: tideBlue), '${n.high ? 'High' : 'Low'} ${fmtTime(n.time)}'),
          ]))),
          IconButton(
            tooltip: 'Hide weather', icon: Icon(Icons.close, size: 18, color: context.muted), constraints: const BoxConstraints.tightFor(width: 38, height: 42), padding: EdgeInsets.zero,
            onPressed: () {
              _store.saveSettings({'weatherStrip': false});
              context.toast('Weather hidden. Turn it back on under Layers.');
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _showLayers(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (ctx) => ListenableBuilder(
          listenable: _store,
          builder: (ctx, _) {
            final current = _store.settings['mapStyle'] as String;
            Widget option(String id, String name, IconData icon) => Expanded(
                  child: Semantics(
                    selected: current == id, button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _store.saveSettings({'mapStyle': id}),
                      child: Column(children: [
                        Container(
                          height: 56, margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(color: current == id ? accent : ctx.chip, borderRadius: BorderRadius.circular(16)),
                          child: Center(child: Icon(icon, color: current == id ? Colors.white : ctx.cs.onSurface)),
                        ),
                        const SizedBox(height: 6),
                        Text(name, style: TextStyle(fontSize: 13, fontWeight: current == id ? FontWeight.w800 : FontWeight.w500)),
                      ]),
                    ),
                  ),
                );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Map style', style: ctx.tt.headlineSmall),
                  const SizedBox(height: 12),
                  Row(children: [option('auto', 'Auto', Icons.brightness_auto_outlined), for (final m in mapStyles) option(m.id, m.name, m.icon)]),
                  const SizedBox(height: 10),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Weather bar'), subtitle: const Text('Wind, swell, water and next tide'), value: _store.settings['weatherStrip'] == true, onChanged: (v) => _store.saveSettings({'weatherStrip': v})),
                  StatefulBuilder(builder: (_, set) => SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Heat zones'), subtitle: const Text('Where the score is best, hour by hour'), value: _heat, onChanged: (v) { setState(() => _heat = v); set(() {}); })),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Spot names'), value: _store.settings['spotLabels'] == true, onChanged: (v) => _store.saveSettings({'spotLabels': v})),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Sea marks'), subtitle: const Text('Lights, buoys and harbour marks, © OpenSeaMap'), value: _store.settings['seaMarks'] == true, onChanged: (v) => _store.saveSettings({'seaMarks': v})),
                  Text('Red dashed areas are no-fishing zones. Outlines are approximate and not every closure is shown: follow the signs on site.', style: TextStyle(color: ctx.muted, fontSize: 13.5)),
                ]),
              ),
            );
          },
        ),
      );

  int? _scoreNow(Spot s) {
    final ser = st.seriesFor(s.habitat);
    return ser == null || ser.hours.isEmpty ? null : ser.hours[ser.nowIndex()].s.score;
  }

  Widget _heatBar() {
    final ser = st.seriesFor('mixed');
    final when = ser == null ? null : ser.hours[math.min(ser.hours.length - 1, ser.nowIndex() + _heatOffset.round())].h.time;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Material(
        elevation: 3, borderRadius: BorderRadius.circular(12), color: context.cs.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Heat zones at '),
              TextSpan(text: when == null ? '—' : '${weekdays[when.weekday - 1]} ${fmtTime(when)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ])),
            Slider(value: _heatOffset, min: 0, max: 71, divisions: 71, activeColor: accent, onChanged: (v) => setState(() => _heatOffset = v)),
            Row(children: [
              Text('Low', style: TextStyle(fontSize: 12, color: context.muted)),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 8, decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: const LinearGradient(colors: [Color(0xFF2B6CB0), Color(0xFF38B2AC), Color(0xFFECC94B), Color(0xFFED8936), Color(0xFFE53E3E)])))),
              const SizedBox(width: 8),
              Text('High', style: TextStyle(fontSize: 12, color: context.muted)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _StatusChip extends StatefulWidget {
  final String text;
  final bool loading;
  const _StatusChip({required this.text, required this.loading});
  @override
  State<_StatusChip> createState() => _StatusChipState();
}

class _StatusChipState extends State<_StatusChip> {
  bool _visible = true;
  Timer? _t;
  @override
  void didUpdateWidget(_StatusChip old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.loading != widget.loading) _arm();
  }

  @override
  void initState() {
    super.initState();
    _arm();
  }

  void _arm() {
    _t?.cancel();
    _visible = true;
    if (!widget.loading) _t = Timer(const Duration(seconds: 3), () => mounted ? setState(() => _visible = false) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: _visible ? 1 : 0, duration: const Duration(milliseconds: 300),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: sea, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.loading) const Padding(padding: EdgeInsets.only(right: 8), child: SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
            Text(widget.text, style: const TextStyle(color: Colors.white)),
          ]),
        ),
      );
}

/// Buttons joined into one quiet control.
class _ToolGroup extends StatelessWidget {
  final List<_Tool> tools;
  const _ToolGroup(this.tools);
  @override
  Widget build(BuildContext context) => Material(
        elevation: 2, shadowColor: Colors.black45, borderRadius: BorderRadius.circular(18), color: context.cs.surface, clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, t) in tools.indexed) ...[if (i > 0) Container(width: 28, height: 1, color: context.chip), t],
        ]),
      );
}

class _Tool extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _Tool({required this.icon, required this.tip, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: InkWell(onTap: onTap, child: SizedBox.square(dimension: 48, child: Icon(icon, size: 23, color: context.cs.onSurface))),
      );
}
