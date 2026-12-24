import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/util.dart';
import '../data/models.dart';
import '../data/protected.dart';
import '../data/species.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/conditions.dart';
import '../services/store.dart';
import 'dialogs.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/fishing_fx.dart';
import 'widgets/spot_gallery.dart';

class SpotDetails extends StatefulWidget {
  final Spot spot;
  final ScrollController? scroll;
  final VoidCallback onClose;
  const SpotDetails({super.key, required this.spot, this.scroll, required this.onClose});
  @override
  State<SpotDetails> createState() => _SpotDetailsState();
}

class _SpotDetailsState extends State<SpotDetails> {
  late Future<Conditions> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SpotDetails old) {
    super.didUpdateWidget(old);
    if (old.spot.id != widget.spot.id) _load();
  }

  void _load() => _future = Api.instance.conditions(widget.spot.pos, model: Store.instance.settings['model'] as String);

  @override
  Widget build(BuildContext context) {
    final spot = widget.spot;
    return FutureBuilder<Conditions>(
      future: _future,
      builder: (context, snap) {
        final children = <Widget>[_header(spot, null)];
        if (snap.connectionState != ConnectionState.done) {
          children.add(const Padding(padding: EdgeInsets.all(20), child: Center(child: CastLoader())));
        } else if (snap.hasError) {
          children.add(const WarnBox('Could not reach the weather service. Check your connection.'));
          children.add(TextButton(onPressed: () => setState(_load), child: const Text('Retry')));
        } else {
          children
            ..clear()
            ..addAll(_body(spot, snap.data!));
        }
        return ListView(controller: widget.scroll, padding: const EdgeInsets.fromLTRB(18, 8, 18, 32), children: [
          Center(child: Container(width: 44, height: 5, margin: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(color: context.chip, borderRadius: BorderRadius.circular(3)))),
          ...children,
        ]);
      },
    );
  }

  Widget _header(Spot spot, ScoredHour? h) {
    final st = AppState.instance;
    final dist = st.userPos == null ? '' : '${haversineKm(st.userPos!, spot.pos).toStringAsFixed(1)} km away · ';
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(spot.name, style: context.tt.headlineSmall?.copyWith(height: 1.1, fontSize: 24)),
          const SizedBox(height: 4),
          Text('$dist${habitats[spot.habitat] ?? 'Coast'} · ${spot.source}', style: TextStyle(color: context.muted)),
          if (spot.note != null && spot.note!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(spot.note!)),
        ]),
      ),
      if (h != null) Padding(padding: const EdgeInsets.only(left: 10), child: ScoreGauge(h.s.score, size: 70)),
      IconButton(onPressed: widget.onClose, icon: const Icon(Icons.close), tooltip: 'Close'),
    ]);
  }

  void _directions(Spot s) => launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${s.lat},${s.lng}'), mode: LaunchMode.externalApplication);

  /// The two things people do most, with the rest behind a menu.
  Widget _actions(Spot spot, DaySummary today) {
    final store = Store.instance;
    final avoided = ((store.settings['avoidSpots'] as List?) ?? const []).cast<String>();
    final hidden = avoided.contains(spot.id);
    final open = noFishingReason(spot) == null;
    return Row(children: [
      Expanded(
        child: open
            ? FilledButton.icon(onPressed: () => AppState.instance.goTab(2), icon: const Icon(Icons.event_available), label: const Text('Plan a trip'))
            : OutlinedButton.icon(onPressed: () => AppState.instance.goTab(1), icon: const Icon(Icons.cloud_outlined), label: const Text('Forecast')),
      ),
      const SizedBox(width: 8),
      IconButton.outlined(tooltip: 'Directions', onPressed: () => _directions(spot), icon: const Icon(Icons.directions_outlined), style: IconButton.styleFrom(fixedSize: const Size(50, 50))),
      PopupMenuButton<VoidCallback>(
        tooltip: 'More', icon: const Icon(Icons.more_horiz),
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          PopupMenuItem(value: () => AppState.instance.goTab(1), child: const Text('14-day forecast')),
          PopupMenuItem(value: () => tripDialog(context, spotName: spot.name), child: const Text('Log a trip')),
          PopupMenuItem(value: () => reminderDialog(context, title: 'Fishing at ${spot.name}', spotName: spot.name), child: const Text('Remind me')),
          PopupMenuItem(
            value: () async {
              await store.saveSettings({'avoidSpots': hidden ? (avoided.toList()..remove(spot.id)) : [...avoided, spot.id]});
              if (mounted) context.toast(hidden ? 'Back in your suggestions' : 'No longer suggested');
            },
            child: Text(hidden ? 'Suggest this spot' : 'Stop suggesting'),
          ),
          if (spot.custom)
            PopupMenuItem(value: () { store.remove('spots', spot.id); widget.onClose(); context.toast('Spot deleted'); }, child: Text('Delete spot', style: TextStyle(color: context.cs.error)))
          else
            PopupMenuItem(value: () { store.put('spots', {...spot.toJson(), 'id': 'my-${spot.id}'}); context.toast('Saved to My spots'); }, child: const Text('Save to My spots')),
        ],
      ),
    ]);
  }

  List<Widget> _body(Spot spot, Conditions cond) {
    final ser = scoreSeries(cond, spot.habitat);
    final sh = ser.hours[ser.nowIndex()];
    final h = sh.h;
    final today = ser.days.firstWhere((d) => d.day.key == h.dayKey, orElse: () => ser.days.first);
    final best = ser.days.take(7).reduce((a, b) => b.score > a.score ? b : a);
    final moon = moonPhase(h.time);
    final fish = speciesFor(spot.habitat, sst: h.sst, country: AppState.instance.country);
    final baits = bestBaits(fish);
    final w = weatherOf(h.code, day: h.isDay);
    final tide = sh.tide;
    final nextTides = ser.extremes.where((e) => e.time.isAfter(DateTime.now())).take(4).toList();
    final commonSizes = fish.where((f) => f.likelihood == 'Common').take(3).map((f) => f.sp.typical.split('·').first.trim()).toSet().join(', ');

    Widget tile(Widget icon, String big, String small) => Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: context.chip, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 26, child: icon),
            Text(big, style: context.tt.titleLarge?.copyWith(height: 1.1)),
            Text(small, style: TextStyle(fontSize: 12.5, color: context.muted, height: 1.2), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        );

    return [
      _header(spot, sh),
      if (noFishingReason(spot) case final why?) WarnBox(why),
      for (final x in sh.s.warnings) WarnBox(x),
      const SizedBox(height: 12),
      _actions(spot, today),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth > 320 ? 3 : 2;
        final tiles = [
          tile(Icon(w.icon, color: w.color), '${h.temp?.round() ?? '–'}°', w.text),
          tile(WindArrow(h.windDir, size: 24), '${h.wind?.round() ?? '–'} km/h', '${compass(h.windDir)} · gust ${h.gust?.round() ?? '–'}'),
          tile(const Icon(Icons.waves, color: tideBlue), h.wave != null ? '${h.wave!.toStringAsFixed(1)} m' : '–', 'Swell${h.wavePeriod != null ? ' · ${h.wavePeriod!.round()} s' : ''}'),
          tile(const Icon(Icons.thermostat, color: Color(0xFFE5484D)), h.sst != null ? '${h.sst!.toStringAsFixed(1)}°' : '–', 'Water'),
          tile(const Icon(Icons.wb_sunny_outlined, color: Color(0xFFF6C343)), 'UV ${h.uv?.round() ?? '–'}', '${fmtTime(today.day.sunrise)} – ${fmtTime(today.day.sunset)}'),
          tile(MoonIcon(moon.frac, size: 24, south: spot.lat < 0), '${(moon.illum * 100).round()}%', moon.name),
        ];
        return GridView(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 104),
          shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(), children: tiles,
        );
      }),
      const SizedBox(height: 10),
      if (tide != null)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: tideBlue.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(tide.state, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(moon.tideType, style: TextStyle(color: context.muted)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: tide.progress, minHeight: 8, color: tideBlue, backgroundColor: tideBlue.withValues(alpha: .25))),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in nextTides)
                Pill('${e.high ? 'High' : 'Low'} ${fmtTime(e.time)} · ${e.height.clamp(0, 99).toStringAsFixed(2)} m', fg: e.high ? const Color(0xFF1D6FA5) : null, bg: context.cs.surface),
            ]),
          ]),
        )
      else if (spot.habitat != 'freshwater')
        Text('No tide model for this exact point.', style: TextStyle(color: context.muted)),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(color: context.chip, borderRadius: BorderRadius.circular(12)),
        child: ExpansionTile(
          shape: const Border(), collapsedShape: const Border(),
          title: Text('Why ${sh.s.score}? · Best today ${today.window == null ? '—' : '${fmtTime(today.window!.start)}–${fmtTime(today.window!.end)}'}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          children: [
            for (final f in sh.s.factors)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  SizedBox(width: 82, child: Text(f.label)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: f.value, minHeight: 8, color: scoreColor(f.value * 100), backgroundColor: context.cs.surface)),
                      Text(f.note, style: TextStyle(fontSize: 12.5, color: context.muted)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text.rich(TextSpan(children: [
        const TextSpan(text: 'Best day this week: '),
        TextSpan(text: weekdaysLong[best.day.date.weekday - 1], style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: ' (${best.score})${best.window != null ? ' ${fmtTime(best.window!.start)}–${fmtTime(best.window!.end)}' : ''}'),
      ])),
      const SizedBox(height: 10),
      SpotGallery(spot),
      const SizedBox(height: 14),
      Text('Bring this bait', style: context.tt.titleLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final b in baits) Pill(b, bg: context.chip, fg: context.cs.primary),
      ]),
      const SizedBox(height: 18),
      Text('What you can expect', style: context.tt.titleLarge),
      if (fish.isEmpty)
        Text('Species guide currently covers South African waters.', style: TextStyle(color: context.muted))
      else ...[
        Text('Most fish landed here: ${commonSizes.isEmpty ? fish.first.sp.typical : commonSizes}. Sizes are typical catches, not records.',
            style: TextStyle(color: context.muted, fontSize: 13.5)),
        const SizedBox(height: 10),
        for (final m in fish) Padding(padding: const EdgeInsets.only(bottom: 12), child: FishCard(m)),
      ],
      Text('Weather: Open-Meteo (${cond.model}) · Tide: Open-Meteo marine model (timing corrected for Gqeberha, heights above lowest low, not for navigation) · Spots: OpenStreetMap. '
          'Always check DFFE regulations and carry your permit.', style: TextStyle(color: context.muted, fontSize: 12.5)),
    ];
  }
}
