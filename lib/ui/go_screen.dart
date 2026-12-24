import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/util.dart';
import '../data/models.dart';
import '../data/protected.dart';
import '../data/species.dart';
import '../data/spot_photos.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/conditions.dart';
import '../services/game_plan.dart';
import '../services/notifications.dart';
import '../services/store.dart';
import 'dialogs.dart';
import 'session_screen.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/fishing_fx.dart';
import 'widgets/rig_diagram.dart';
import 'widgets/scene.dart';
import 'widgets/spot_gallery.dart';

/// "When should I go, where, and what do I do there?"
class GoScreen extends StatefulWidget {
  const GoScreen({super.key});
  @override
  State<GoScreen> createState() => _GoScreenState();
}

class _GoScreenState extends State<GoScreen> {
  static const _tabIndex = 2;
  final st = AppState.instance;
  final store = Store.instance;

  final Map<String, Series> _series = {};
  String _loadKey = '';
  bool _loading = false, _failed = false;
  Spot? _spot;
  String? _lastSelected, _dayKey, _target;
  DateTime? _windowStart;

  int get _hours => (store.settings['sessionHours'] as num).toInt();
  bool get _night => store.settings['nightFishing'] == true;
  bool get _skipRocks => store.settings['skipRocks'] == true;
  List<String> get _avoid => ((store.settings['avoidSpots'] as List?) ?? const []).cast<String>();

  /// Own spots plus local picks, without closed, avoided or (optionally) rocky ones.
  List<Spot> get _candidates => st.spots
      .where((s) => (s.custom || s.id.startsWith('seed-')) && noFishingReason(s) == null && !_avoid.contains(s.id) && !(_skipRocks && s.habitat == 'rock'))
      .take(16)
      .toList();

  void _sync() {
    if (st.tab != _tabIndex) return;
    final sel = st.selected;
    if (sel != null && sel.id != _lastSelected && noFishingReason(sel) == null) {
      _spot = sel;
      _windowStart = null;
    }
    _lastSelected = sel?.id;
    final spots = {for (final s in [..._candidates, ?_spot]) s.id: s}.values.toList();
    final model = store.settings['model'] as String;
    final key = '$model|${spots.map((s) => '${s.id}${s.lat}${s.lng}${s.habitat}').join('|')}';
    if (key == _loadKey || spots.isEmpty) return;
    _loadKey = key;
    _load(spots, model, key);
  }

  Future<void> _load(List<Spot> spots, String model, String key) async {
    _loading = true;
    _failed = false;
    final loaded = <String, Series>{};
    await Future.wait([
      for (final s in spots)
        Api.instance.conditions(s.pos, model: model).then((c) => loaded[s.id] = scoreSeries(c, s.habitat), onError: (_) => Series(const [], const [], const [])),
    ]);
    if (!mounted || key != _loadKey) return;
    setState(() {
      _series
        ..clear()
        ..addAll(loaded);
      _loading = false;
      _failed = loaded.isEmpty;
    });
  }

  Future<void> _refresh() async {
    setState(() => _loadKey = '');
  }

  SessionWindow? _bestOf(String spotId, String dayKey) {
    final d = _series[spotId]?.days.where((d) => d.day.key == dayKey).firstOrNull;
    return d == null ? null : bestSessions(d, _hours, night: _night, max: 1).firstOrNull;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([st, store]),
        builder: (context, _) {
          _sync();
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: context.wide ? 32 : 16, vertical: 18),
              children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content(context))))],
            ),
          );
        },
      );

  List<Widget> _content(BuildContext context) {
    final saved = _savedPlans();
    if (_loading && _series.isEmpty) {
      return [const SizedBox(height: 60), const CastLoader(label: 'Checking your spots'), const SizedBox(height: 40), ...saved];
    }
    if (_failed) {
      return [const WarnBox('Forecast unreachable. Saved plans still work offline.'), TextButton(onPressed: _refresh, child: const Text('Try again')), ...saved];
    }
    final spots = {for (final s in [..._candidates, ?_spot]) s.id: s}.values.where((s) => _series.containsKey(s.id)).toList();
    if (spots.isEmpty) return [const WarnBox('No spots in range. Add one on the map, or show rocky spots.'), _filters(context), ...saved];

    // With no spot chosen, open on the best spot + day of the next week.
    var spot = spots.where((s) => s.id == _spot?.id).firstOrNull;
    if (spot == null) {
      var top = -1;
      for (final s in spots) {
        for (final d in _series[s.id]!.days.take(7)) {
          final w = _bestOf(s.id, d.day.key);
          if (w != null && w.score > top) {
            top = w.score;
            spot = s;
            _dayKey = d.day.key;
          }
        }
      }
      spot ??= spots.first;
      _spot = spot;
    }
    final ser = _series[spot.id]!;
    if (ser.days.isEmpty) return [const WarnBox('No forecast for this spot.'), _filters(context), ...saved];
    final day = ser.days.where((d) => d.day.key == _dayKey).firstOrNull ?? _bestDay(spot, ser);
    final sessions = bestSessions(day, _hours, night: _night);
    final window = sessions.where((w) => w.start == _windowStart).firstOrNull ?? sessions.firstOrNull;

    return [
      _headline(context, spot, day, window, spots),
      const SizedBox(height: 14),
      _section(context, 'Bite clock', [
        BiteClock(ser),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => openSession(context, spot!),
          icon: const Icon(Icons.play_arrow), label: Text(activeSession == null ? 'Start fishing' : 'Back to live session'),
        ),
      ]),
      _section(context, 'Good days', [_calendar(context, spot, ser, day), const SizedBox(height: 10), _filters(context)]),
      _section(context, 'Best times, ${fmtDay(day.day.date)}', [
        SizedBox(height: 132, child: CustomPaint(size: Size.infinite, painter: _HourStrip(day, window, context.muted, context.cs.onSurface))),
        const SizedBox(height: 10),
        if (sessions.isEmpty) Text('No $_hours-hour session left on this day.', style: TextStyle(color: context.muted)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in sessions)
            ChoiceChip(
              selected: w == window, showCheckmark: false,
              avatar: CircleAvatar(backgroundColor: scoreColor(w.score), radius: 7),
              label: Text('${fmtTime(w.start)}–${fmtTime(w.end)}  ${w.score}'),
              onSelected: (_) => setState(() => _windowStart = w.start),
            ),
        ]),
      ]),
      _section(context, 'Where to go that day', _ranking(context, spots, spot, day)),
      if (window != null) ..._plan(context, spot, ser, day, window),
      ...saved,
      Text('Scores are rules of thumb from tide, wind, swell, pressure, light, water temperature, rain and moon. They do not guarantee fish. '
          'Tides come from an ocean model: use official tables for safety.', style: TextStyle(color: context.muted, fontSize: 13)),
      const SizedBox(height: 20),
    ];
  }

  DaySummary _bestDay(Spot spot, Series ser) => ser.days.take(7).reduce((a, b) =>
      (_bestOf(spot.id, b.day.key)?.score ?? 0) > (_bestOf(spot.id, a.day.key)?.score ?? 0) ? b : a);

  Widget _section(BuildContext context, String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: context.tt.headlineSmall), const SizedBox(height: 10), ...children]),
          ),
        ),
      );

  SceneLight _lightAt(DateTime t, DaySummary d) {
    int gap(DateTime x) => t.difference(x).inMinutes.abs();
    if (gap(d.day.sunrise) <= 90 || gap(d.day.sunset) <= 90) return SceneLight.dawn;
    return t.isBefore(d.day.sunrise) || t.isAfter(d.day.sunset) ? SceneLight.night : SceneLight.day;
  }

  Widget _headline(BuildContext context, Spot spot, DaySummary day, SessionWindow? w, List<Spot> spots) {
    final score = w?.score ?? 0;
    final verdict = w == null ? 'Too late today' : score >= 65 ? 'Go fishing' : score >= 45 ? 'Worth a try' : 'Skip this one';
    final fish = speciesFor(spot.habitat, month: day.day.date.month, country: st.country).where((m) => !m.closed).take(3).toList();
    const shade = [Shadow(blurRadius: 10, color: Color(0x99042048))];
    Widget bubble(SpeciesMatch m, double size) => Tooltip(
          message: m.sp.name,
          child: Container(
            width: size, height: size * .8, padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(18)),
            child: FishSprite(m.sp, height: size * .6),
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(children: [
        Positioned.fill(child: SpotScene(spot.habitat, animate: true, light: _lightAt(w?.start ?? day.day.date, day))),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(verdict, style: context.tt.headlineLarge?.copyWith(color: Colors.white, height: 1.05, fontSize: 36, shadows: shade)),
                    const SizedBox(height: 4),
                    Text('${weekdaysLong[day.day.date.weekday - 1]} ${day.day.date.day} ${months[day.day.date.month - 1]}',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, shadows: shade)),
                    if (w != null) Text('${fmtTime(w.start)}–${fmtTime(w.end)}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, shadows: shade)),
                  ]),
                ),
                if (w != null)
                  Container(
                    width: 74, height: 74, alignment: Alignment.center,
                    decoration: BoxDecoration(color: scoreColor(score), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                    child: Text('$score', style: context.tt.headlineMedium?.copyWith(color: const Color(0xFF0A1F40), height: 1)),
                  ),
              ]),
            ),
            const SizedBox(height: 26),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final (i, m) in fish.indexed) Padding(padding: EdgeInsets.only(top: i.isOdd ? 34 : 0), child: Bobbing(phase: i * .33, child: bubble(m, 84))),
            ]),
            const SizedBox(height: 34),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.place, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: spot.id, isExpanded: true,
                        style: context.tt.titleLarge,
                        items: [for (final s in spots) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
                        onChanged: (id) => _chooseSpot(spots.firstWhere((s) => s.id == id)),
                      ),
                    ),
                  ),
                ]),
                Text('${habitats[spot.habitat]}. ${confidence(_daysAhead(day))}', style: TextStyle(color: context.muted)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  void _chooseSpot(Spot s) => setState(() {
        _spot = s;
        _windowStart = null;
        _target = null;
      });

  int _daysAhead(DaySummary d) {
    final n = DateTime.now();
    return d.day.date.difference(DateTime(n.year, n.month, n.day, 12)).inHours ~/ 24;
  }

  Widget _filters(BuildContext context) => Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        DropdownButton<int>(
          value: _hours,
          items: [for (final h in const [2, 3, 4, 6, 8]) DropdownMenuItem(value: h, child: Text('$h hours'))],
          onChanged: (h) {
            _windowStart = null;
            store.saveSettings({'sessionHours': h});
          },
        ),
        FilterChip(label: const Text('Include night'), selected: _night, onSelected: (v) { _windowStart = null; store.saveSettings({'nightFishing': v}); }),
        FilterChip(label: const Text('Skip rocky spots'), selected: _skipRocks, onSelected: (v) => store.saveSettings({'skipRocks': v})),
      ]);

  Widget _calendar(BuildContext context, Spot spot, Series ser, DaySummary selected) {
    final days = ser.days;
    final lead = days.first.day.date.weekday - 1;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox(),
      for (final d in days) _dayCell(context, spot, d, d == selected),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox());
    }
    return Column(children: [
      Row(children: [for (final n in weekdays) Expanded(child: Center(child: Text(n, style: TextStyle(color: context.muted, fontSize: 13))))]),
      const SizedBox(height: 6),
      for (var r = 0; r < cells.length; r += 7)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [for (final c in cells.sublist(r, r + 7)) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: c))]),
        ),
    ]);
  }

  Widget _dayCell(BuildContext context, Spot spot, DaySummary d, bool selected) {
    final w = _bestOf(spot.id, d.day.key);
    final c = w == null ? context.chip : scoreColor(w.score);
    final rough = _daysAhead(d) > 6;
    return Semantics(
      button: true, selected: selected, label: '${fmtDay(d.day.date)}, score ${w?.score ?? 'none'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() { _dayKey = d.day.key; _windowStart = null; }),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: c.withValues(alpha: rough ? .3 : .85), borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? context.cs.onSurface : Colors.transparent, width: 2.5),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${d.day.date.day}', style: TextStyle(fontSize: 13, color: rough ? context.cs.onSurface : const Color(0xFF10262E))),
            Text(w == null ? '–' : '${w.score}', style: context.tt.titleLarge?.copyWith(height: 1.1, color: rough ? context.cs.onSurface : const Color(0xFF10262E))),
            MoonIcon(d.moon.frac, size: 12, south: spot.lat < 0),
          ]),
        ),
      ),
    );
  }

  /// Scenic cards, best spot first.
  List<Widget> _ranking(BuildContext context, List<Spot> spots, Spot current, DaySummary day) {
    final ranked = [for (final s in spots) if (_bestOf(s.id, day.day.key) case final w?) (spot: s, w: w)]..sort((a, b) => b.w.score.compareTo(a.w.score));
    if (ranked.isEmpty) return [Text('No sessions left on this day.', style: TextStyle(color: context.muted))];
    const shade = [Shadow(blurRadius: 8, color: Color(0xCC042048))];
    return [
      SizedBox(
        height: 178,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: ranked.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final r = ranked[i], on = r.spot.id == current.id;
            return Semantics(
              button: true, selected: on,
              child: GestureDetector(
                onTap: () => _chooseSpot(r.spot),
                child: Container(
                  width: 146,
                  clipBehavior: Clip.antiAlias,
                  foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? accent : Colors.transparent, width: 4)),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
                  child: Stack(fit: StackFit.expand, children: [
                    if (photosOf(r.spot).firstOrNull case final p?) Image.asset(p.asset, fit: BoxFit.cover) else SpotScene(r.spot.habitat, light: _lightAt(r.w.start, day)),
                    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00042048), Color(0xD9042048)]))),
                    Positioned(
                      top: 10, right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: scoreColor(r.w.score), borderRadius: BorderRadius.circular(12)),
                        child: Text('${r.w.score}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF0A1F40))),
                      ),
                    ),
                    Positioned(
                      left: 12, right: 10, bottom: 12,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.spot.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, height: 1.15, shadows: shade)),
                        Text('${fmtTime(r.w.start)}–${fmtTime(r.w.end)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, shadows: shade)),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  int _driveMinutes(Spot s) {
    final from = st.userPos ?? defaultCenter;
    // Roads run ~30% longer than a straight line; average about 60 km/h.
    return math.max(10, (haversineKm(from, s.pos) * 1.3 / 5).round() * 5);
  }

  List<Widget> _plan(BuildContext context, Spot spot, Series ser, DaySummary day, SessionWindow w) {
    final plan = buildGamePlan(spot: spot, series: ser, day: day, window: w, driveMin: _driveMinutes(spot), targetId: _target, country: st.country);
    final options = speciesFor(spot.habitat, month: w.start.month, country: st.country).where((m) => !m.closed).toList();
    final h = plan.mid.h;
    return [
      _section(context, 'Game plan', [
        SpotGallery(spot),
        const SizedBox(height: 12),
        for (final x in plan.warnings) WarnBox(x),
        if (plan.warnings.isNotEmpty) const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(18)),
          child: Wrap(spacing: 14, runSpacing: 8, children: [
          _fact(Icons.air, '${h.wind?.round() ?? '–'} km/h ${compass(h.windDir)}'),
          if (h.wave != null && spot.habitat != 'freshwater') _fact(Icons.waves, '${h.wave!.toStringAsFixed(1)} m swell'),
          if (h.sst != null && spot.habitat != 'freshwater') _fact(Icons.thermostat, '${h.sst!.round()}° water'),
          _fact(weatherOf(h.code, day: h.isDay).icon, '${h.temp?.round() ?? '–'}°, ${weatherOf(h.code, day: h.isDay).text.toLowerCase()}'),
          if (h.precipProb != null) _fact(Icons.umbrella_outlined, '${h.precipProb}% rain'),
          ]),
        ),
        const SizedBox(height: 12),
        for (final f in plan.helping) _reason(context, f, true),
        for (final f in plan.hurting) _reason(context, f, false),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text('Target fish', style: context.tt.titleLarge)),
          DropdownButton<String?>(
            value: options.any((o) => o.sp.id == _target) ? _target : null,
            items: [const DropdownMenuItem(value: null, child: Text('Most likely')), for (final o in options) DropdownMenuItem(value: o.sp.id, child: Text(o.sp.name))],
            onChanged: (v) => setState(() => _target = v),
          ),
        ]),
        const SizedBox(height: 8),
        if (plan.fish.isEmpty) Text('No species guide for this area yet.', style: TextStyle(color: context.muted)),
        LayoutBuilder(builder: (context, c) {
          final width = c.maxWidth > 560 ? (c.maxWidth - 20) / 3 : c.maxWidth * .72;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final m in plan.fish) Padding(padding: const EdgeInsets.only(right: 10), child: SizedBox(width: width, child: _fishTile(context, m)))]),
          );
        }),
        const SizedBox(height: 14),
        Text('Bait to take', style: context.tt.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final b in plan.baits) Pill(b, bg: context.chip, fg: context.cs.primary)]),
        const SizedBox(height: 16),
        Text('Rigs', style: context.tt.titleLarge),
        for (final r in plan.rigs) ...[const SizedBox(height: 8), Text('${r.name}, ${r.rod}', style: const TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 6), RigDiagram(r)],
        const SizedBox(height: 8),
        Text('Hour by hour', style: context.tt.titleLarge),
        const SizedBox(height: 8),
        _Timeline(steps: [for (final s in plan.steps) s.toJson()]),
        const SizedBox(height: 8),
        Text('Releasing fish? Wet your hands, support the belly and keep it out of the water under 30 seconds.', style: TextStyle(color: context.muted)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(onPressed: () => _save(plan), icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Save plan + reminders')),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: plan.toText()));
              if (context.mounted) context.toast('Plan copied. Paste it in WhatsApp.');
            },
            icon: const Icon(Icons.copy), label: const Text('Copy'),
          ),
          OutlinedButton.icon(onPressed: () => _directions(spot.lat, spot.lng), icon: const Icon(Icons.directions_outlined), label: const Text('Directions')),
        ]),
      ]),
    ];
  }

  void _directions(double lat, double lng) => launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'), mode: LaunchMode.externalApplication);

  Widget _fact(IconData i, String t) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 20, color: Colors.white), const SizedBox(width: 6), Text(t, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white))]);

  Widget _reason(BuildContext context, Factor f, bool helps) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(helps ? Icons.thumb_up_alt : Icons.thumb_down_alt, size: 18, color: helps ? good : const Color(0xFFE5484D)),
          const SizedBox(width: 8),
          Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${f.label}  ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: f.note)]))),
        ]),
      );

  Widget _fishTile(BuildContext context, SpeciesMatch m) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: context.chip, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(onTap: () => openFishPhoto(context, m.sp), child: FishPhotoImage(m.sp)),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.sp.name, style: context.tt.titleLarge),
              Text('${m.likelihood}, ${m.sp.typical.split('·').first.trim()}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(m.sp.bait.first, style: TextStyle(color: context.muted)),
              Text(m.sp.reg, style: TextStyle(color: context.muted)),
              FishPhotoCredit(m.sp),
            ]),
          ),
        ]),
      );

  Future<void> _save(GamePlan p) async {
    final leave = p.steps.firstWhere((s) => s.kind == StepKind.travel).at;
    final id = 'plan-${p.spot.id}-${p.window.start.millisecondsSinceEpoch}';
    await Notifications.instance.requestPermission();
    await store.put('plans', {
      'id': id, 'spot': p.spot.toJson(), 'start': p.window.start.millisecondsSinceEpoch, 'end': p.window.end.millisecondsSinceEpoch,
      'score': p.window.score, 'fish': [for (final f in p.fish) f.sp.name], 'baits': p.baits, 'steps': [for (final s in p.steps) s.toJson()],
    }, silent: true);
    final now = DateTime.now();
    final eve = p.steps.where((s) => s.kind == StepKind.prep).firstOrNull?.at;
    final alarms = [
      if (eve != null) ('$id-pack', 'pack', 'Pack for ${p.spot.name} tomorrow', eve),
      ('$id-leave', 'custom', 'Leave in 30 min for ${p.spot.name}', leave.subtract(const Duration(minutes: 30))),
    ];
    for (final (rid, type, title, at) in alarms) {
      if (at.isAfter(now)) await store.put('reminders', {'id': rid, 'type': type, 'title': title, 'at': at.millisecondsSinceEpoch, 'spotName': p.spot.name}, silent: true);
    }
    store.touch();
    if (mounted) context.toast('Plan saved. Find it below.');
  }

  List<Widget> _savedPlans() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 12)).millisecondsSinceEpoch;
    final plans = store.list('plans').where((p) => (p['end'] as num) > cutoff).toList()..sort((a, b) => (a['start'] as num).compareTo(b['start'] as num));
    return [
      for (final p in plans)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _SavedPlan(p, liveScore: _liveScore(p), onDirections: () => _directions((p['spot']['lat'] as num).toDouble(), (p['spot']['lng'] as num).toDouble())),
        ),
    ];
  }

  /// Today's forecast for a saved session, so a changed forecast is visible.
  int? _liveScore(Doc p) {
    final hrs = _series[p['spot']['id']]?.hours.where((x) {
      final t = x.h.time.millisecondsSinceEpoch;
      return t >= (p['start'] as num) && t < (p['end'] as num);
    }).toList();
    if (hrs == null || hrs.isEmpty) return null;
    return (hrs.fold<int>(0, (s, x) => s + x.s.score) / hrs.length).round();
  }
}

class _SavedPlan extends StatelessWidget {
  final Doc p;
  final int? liveScore;
  final VoidCallback onDirections;
  const _SavedPlan(this.p, {required this.liveScore, required this.onDirections});

  @override
  Widget build(BuildContext context) {
    final start = DateTime.fromMillisecondsSinceEpoch((p['start'] as num).toInt()), end = DateTime.fromMillisecondsSinceEpoch((p['end'] as num).toInt());
    final steps = [for (final s in p['steps'] as List) Map<String, dynamic>.from(s as Map)];
    final done = steps.where((s) => s['done'] == true).length;
    final saved = (p['score'] as num).toInt();
    final changed = liveScore != null && (liveScore! - saved).abs() >= 8;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(), collapsedShape: const Border(),
        leading: const Icon(Icons.bookmark, color: accent),
        title: Text('${p['spot']['name']}', style: context.tt.titleLarge),
        subtitle: Text('${fmtDay(start)}, ${fmtTime(start)}–${fmtTime(end)} · $done/${steps.length} done'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (changed) WarnBox('Forecast changed since you saved: $saved to $liveScore.'),
          const SizedBox(height: 10),
          _Timeline(
            steps: steps,
            onToggle: (i) {
              steps[i]['done'] = steps[i]['done'] != true;
              Store.instance.put('plans', {...p, 'steps': steps});
            },
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: () => tripDialog(context, spotName: p['spot']['name'] as String), child: const Text('Log trip')),
            OutlinedButton(onPressed: onDirections, child: const Text('Directions')),
            TextButton(
              onPressed: () async {
                final id = p['id'] as String;
                for (final r in ['$id-pack', '$id-leave']) {
                  if (Store.instance.get('reminders', r) != null) await Store.instance.remove('reminders', r);
                }
                await Store.instance.remove('plans', id);
              },
              child: const Text('Delete plan'),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Vertical timed steps. With [onToggle], each step can be ticked off.
class _Timeline extends StatelessWidget {
  final List<Map<String, dynamic>> steps;
  final void Function(int)? onToggle;
  const _Timeline({required this.steps, this.onToggle});

  static const _look = <String, (IconData, Color)>{
    'prep': (Icons.backpack_outlined, Color(0xFF7E57C2)), 'travel': (Icons.directions_car_outlined, Color(0xFF546E7A)), 'rig': (Icons.construction, Color(0xFF546E7A)),
    'fish': (Icons.phishing, accent), 'tide': (Icons.waves, tideBlue), 'light': (Icons.nightlight_outlined, Color(0xFFB8860B)),
    'move': (Icons.visibility_outlined, Color(0xFF00897B)), 'finish': (Icons.check, good),
  };

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < steps.length; i++) _row(context, i),
      ]);

  Widget _row(BuildContext context, int i) {
    final s = steps[i], done = s['done'] == true;
    final at = DateTime.fromMillisecondsSinceEpoch((s['at'] as num).toInt());
    final (icon, color) = _look[s['kind']] ?? (Icons.circle_outlined, sea2);
    return InkWell(
      onTap: onToggle == null ? null : () => onToggle!(i),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 48, child: Padding(padding: const EdgeInsets.only(top: 6), child: Text(fmtTime(at), style: const TextStyle(fontWeight: FontWeight.w700)))),
          Column(children: [
            CircleAvatar(radius: 16, backgroundColor: done ? good : color, child: Icon(done ? Icons.check : icon, size: 18, color: Colors.white)),
            if (i < steps.length - 1) Expanded(child: Container(width: 3, color: context.chip)),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s['title']}${s['kind'] == 'prep' ? ' (evening before)' : ''}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, decoration: done ? TextDecoration.lineThrough : null)),
                Text('${s['body']}', style: TextStyle(color: done ? context.muted : null)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 24 score bars with the tide line, sunrise/sunset and the chosen session marked.
class _HourStrip extends CustomPainter {
  final DaySummary d;
  final SessionWindow? w;
  final Color muted, ink;
  _HourStrip(this.d, this.w, this.muted, this.ink);

  @override
  void paint(Canvas c, Size s) {
    final hrs = d.hours;
    if (hrs.isEmpty) return;
    const top = 20.0, bottom = 20.0;
    final h = s.height - top - bottom, slot = s.width / hrs.length;
    final t0 = hrs.first.h.time;
    double x(DateTime t) => t.difference(t0).inMinutes / 60 * slot;

    for (var i = 0; i < hrs.length; i++) {
      final t = hrs[i].h.time;
      final chosen = w != null && !t.isBefore(w!.start) && t.isBefore(w!.end);
      final v = hrs[i].s.score / 100 * h;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * slot + 1, top + h - v, slot - 2, v), const Radius.circular(3)), Paint()..color = scoreColor(hrs[i].s.score).withValues(alpha: chosen ? 1 : .38));
    }
    if (w != null) {
      final r = Rect.fromLTRB(x(w!.start), top - 2, math.min(s.width, x(w!.end)), top + h);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    final levels = hrs.map((x) => x.h.seaLevel).whereType<double>().toList();
    if (levels.length == hrs.length && d.tides.isNotEmpty) {
      final lo = levels.reduce(math.min), hi = levels.reduce(math.max), span = hi - lo == 0 ? 1.0 : hi - lo;
      final p = Path();
      for (var i = 0; i < levels.length; i++) {
        final o = Offset((i + .5) * slot, top + h * .9 - (levels[i] - lo) / span * h * .75);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      c.drawPath(p, Paint()..color = const Color(0xFF1D6FA5)..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
      for (final e in d.tides) {
        _text(c, '${e.high ? 'High' : 'Low'} ${fmtTime(e.time)}', x(e.time), 0, s.width, const Color(0xFF3B8FC4));
      }
    }
    for (final (t, col) in [(d.day.sunrise, const Color(0xFFE09B00)), (d.day.sunset, const Color(0xFFE09B00))]) {
      c.drawLine(Offset(x(t), top), Offset(x(t), top + h), Paint()..color = col..strokeWidth = 2);
    }
    for (var i = 0; i < hrs.length; i += 6) {
      _text(c, fmtTime(hrs[i].h.time), (i + .5) * slot, s.height - 16, s.width, muted);
    }
  }

  void _text(Canvas c, String t, double cx, double y, double maxX, Color col) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: 12.5, color: col, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, Offset((cx - tp.width / 2).clamp(0, math.max(0, maxX - tp.width)).toDouble(), y));
  }

  @override
  bool shouldRepaint(_HourStrip o) => o.d != d || o.w != w || o.ink != ink;
}
