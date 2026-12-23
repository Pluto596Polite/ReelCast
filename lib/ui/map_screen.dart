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
import '../services/conditions.dart';
import 'dialogs.dart';
import 'spot_details.dart';
import 'theme.dart';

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
  bool _sat = false, _heat = false;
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
      listenable: st,
      builder: (context, _) {
        final wide = context.wide;
        final sel = st.selected;
        final map = Stack(children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: defaultCenter,
              initialZoom: defaultZoom,
              onPositionChanged: (cam, gesture) { if (gesture) _onMove(cam); },
              onLongPress: (_, p) => addSpotDialog(context, p),
              onTap: (_, _) => setState(() => _results = []),
            ),
            children: [
              TileLayer(
                urlTemplate: _sat
                    ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                    : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.adriaanvanwyk.reelcast',
                maxZoom: 19,
              ),
              if (_heat) CircleLayer(circles: _heatCircles()),
              MarkerLayer(markers: [
                for (final s in st.spots)
                  Marker(
                    point: s.pos, width: 40, height: 46, alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () { st.select(s); _map.move(s.pos, math.max(_map.camera.zoom, 12)); },
                      child: Tooltip(message: s.name, child: _Pin(score: _scoreNow(s), closed: noFishingReason(s) != null, custom: s.custom, selected: s.id == sel?.id)),
                    ),
                  ),
                if (st.userPos != null)
                  Marker(point: st.userPos!, width: 20, height: 20, child: Container(decoration: BoxDecoration(color: const Color(0xFF2F80ED), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)))),
              ]),
              RichAttributionWidget(alignment: AttributionAlignment.bottomLeft, attributions: [
                TextSourceAttribution(_sat ? 'Imagery © Esri' : '© OpenStreetMap contributors'),
              ]),
            ],
          ),
          // Search
          Positioned(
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
            child: Column(children: [
              _Tool(icon: Icons.my_location, tip: 'My location', onTap: () async {
                final p = await st.locate();
                if (p != null) { _map.move(p, 13); st.reload(p); } else if (context.mounted) { context.toast('Location unavailable — check permission'); }
              }),
              _Tool(icon: Icons.local_fire_department, tip: 'Heat zones', active: _heat, onTap: () => setState(() => _heat = !_heat)),
              _Tool(icon: _sat ? Icons.map_outlined : Icons.satellite_alt, tip: _sat ? 'Map' : 'Satellite', onTap: () => setState(() => _sat = !_sat)),
              _Tool(icon: Icons.add_location_alt_outlined, tip: 'Add spot here', onTap: () => addSpotDialog(context, _map.camera.center)),
            ]),
          ),
          if (_heat) Positioned(left: 12, right: 76, top: 72, child: _heatBar()),
          if (st.loading || st.status.isNotEmpty)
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
            DraggableScrollableSheet(
              key: ValueKey(sel.id),
              initialChildSize: .58, minChildSize: .25, maxChildSize: .95, snap: true,
              builder: (context, scroll) => Material(
                elevation: 12, color: context.cs.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                clipBehavior: Clip.antiAlias,
                child: SpotDetails(spot: sel, scroll: scroll, onClose: () => st.select(null)),
              ),
            ),
        ]);
      },
    );
  }

  int? _scoreNow(Spot s) {
    final ser = st.seriesFor(s.habitat);
    return ser?.hours[ser.nowIndex()].s.score;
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

class _Tool extends StatelessWidget {
  final IconData icon;
  final String tip;
  final bool active;
  final VoidCallback onTap;
  const _Tool({required this.icon, required this.tip, required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Tooltip(
          message: tip,
          child: Material(
            elevation: 3, borderRadius: BorderRadius.circular(12),
            color: active ? accent : context.cs.surface,
            child: InkWell(
              borderRadius: BorderRadius.circular(12), onTap: onTap,
              child: SizedBox.square(dimension: 48, child: Icon(icon, color: active ? Colors.white : context.cs.onSurface)),
            ),
          ),
        ),
      );
}

/// Fish-icon map pin coloured by the current fishing score.
class _Pin extends StatelessWidget {
  final int? score;
  final bool custom, selected, closed;
  const _Pin({this.score, this.closed = false, this.custom = false, this.selected = false});
  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: selected ? 1.2 : 1, duration: const Duration(milliseconds: 150), alignment: Alignment.bottomCenter,
        child: CustomPaint(size: const Size(40, 46), painter: _PinPainter(closed ? const Color(0xFF7A858A) : score == null ? sea : scoreColor(score!), custom)),
      );
}

class _PinPainter extends CustomPainter {
  final Color color;
  final bool custom;
  _PinPainter(this.color, this.custom);
  @override
  void paint(Canvas c, Size s) {
    final pin = Path()
      ..moveTo(20, 45)
      ..cubicTo(20, 45, 4, 28, 4, 18)
      ..arcToPoint(const Offset(36, 18), radius: const Radius.circular(16))
      ..cubicTo(36, 28, 20, 45, 20, 45)
      ..close();
    c.drawShadow(pin, Colors.black, 3, false);
    c.drawPath(pin, Paint()..color = color);
    c.drawPath(pin, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2.5);
    final fish = Path()
      ..moveTo(9, 18)
      ..cubicTo(12, 13.5, 18, 12.8, 22.5, 16)
      ..lineTo(26.5, 13)
      ..lineTo(26.5, 23)
      ..lineTo(22.5, 20)
      ..cubicTo(18, 23.2, 12, 22.5, 9, 18)
      ..close();
    c.drawPath(fish, Paint()..color = Colors.white);
    c.drawCircle(const Offset(13, 17.2), 1.3, Paint()..color = sea);
    if (custom) {
      c.drawCircle(const Offset(33, 6), 6, Paint()..color = Colors.white);
      c.drawCircle(const Offset(33, 6), 4, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(_PinPainter o) => o.color != color || o.custom != custom;
}
