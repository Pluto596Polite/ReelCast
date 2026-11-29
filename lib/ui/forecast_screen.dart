import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/util.dart';
import '../data/models.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/conditions.dart';
import '../services/store.dart';
import 'theme.dart';
import 'widgets/common.dart';

class ForecastScreen extends StatefulWidget {
  const ForecastScreen({super.key});
  @override
  State<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<ForecastScreen> {
  final st = AppState.instance;
  Future<({Spot place, Conditions cond, Series ser})>? _future;
  String _key = '';
  int _day = 0;

  Spot get _place => st.selected ?? Spot(id: 'area', name: 'Map area', habitat: 'mixed', lat: st.center.latitude, lng: st.center.longitude);

  void _ensure() {
    final p = _place;
    final model = Store.instance.settings['model'] as String;
    final key = '${p.id}${p.lat.toStringAsFixed(2)}${p.lng.toStringAsFixed(2)}$model';
    if (key == _key && _future != null) return;
    _key = key;
    _future = Api.instance.conditions(p.pos, model: model).then((c) => (place: p, cond: c, ser: scoreSeries(c, p.habitat)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([st, Store.instance]),
      builder: (context, _) {
        _ensure();
        return FutureBuilder(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) {
              return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const WarnBox('Weather service unreachable. Try again when online.'),
                TextButton(onPressed: () => setState(() => _key = ''), child: const Text('Retry')),
              ]));
            }
            return _content(snap.data!);
          },
        );
      },
    );
  }

  Widget _content(({Spot place, Conditions cond, Series ser}) d) {
    final days = d.ser.days.take(7).toList();
    if (_day >= days.length) _day = 0;
    final ranked = [...days]..sort((a, b) => b.score.compareTo(a.score));
    final thr = (Store.instance.settings['bestDayThreshold'] as num).toInt();
    final top = ranked.first;
    return ListView(padding: EdgeInsets.symmetric(horizontal: context.wide ? 32 : 16, vertical: 20), children: [
      Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, alignment: WrapAlignment.spaceBetween, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.place.name, style: context.tt.headlineLarge),
          Text(st.selected != null ? 'Selected spot · ${d.cond.timezone}' : 'Centre of map — tap a pin to forecast a spot', style: TextStyle(color: context.muted)),
        ]),
        SizedBox(
          width: 250,
          child: DropdownButtonFormField<String>(
            initialValue: d.cond.model,
            decoration: const InputDecoration(labelText: 'Weather model'),
            items: [for (final e in weatherModels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) async {
              await Store.instance.saveSettings({'model': v});
              st.refreshModel();
            },
          ),
        ),
      ]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: good, width: 4))),
        child: Text.rich(TextSpan(style: const TextStyle(fontSize: 16.5), children: [
          const TextSpan(text: 'Best day: '),
          TextSpan(text: '${weekdaysLong[top.day.date.weekday - 1]} ${top.day.date.day} ${months[top.day.date.month - 1]}', style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: '${top.window != null ? ' from ${fmtTime(top.window!.start)} to ${fmtTime(top.window!.end)}' : ''} — ${scoreLabel(top.score)} (${top.score}/100). '
              '${days.where((x) => x.score >= thr).length} good day(s) this week.'),
        ])),
      ),
      const SizedBox(height: 14),
      SizedBox(
        height: 172,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => _dayCard(days[i], i, thr, d.place.lat < 0),
        ),
      ),
      const SizedBox(height: 14),
      _dayDetail(days[_day]),
    ]);
  }

  Widget _dayCard(DaySummary d, int i, int thr, bool south) {
    final w = weatherOf(d.best?.h.code);
    final active = i == _day;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _day = i),
      child: Container(
        width: 108,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: context.cs.surface, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? accent : Colors.transparent, width: 2),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(i == 0 ? 'Today' : weekdays[d.day.date.weekday - 1], style: const TextStyle(fontWeight: FontWeight.w700)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
            decoration: BoxDecoration(color: scoreColor(d.score), borderRadius: BorderRadius.circular(10)),
            child: Text('${d.score}', style: context.tt.titleLarge?.copyWith(color: Colors.white)),
          ),
          Icon(w.icon, color: w.color),
          Row(mainAxisSize: MainAxisSize.min, children: [WindArrow(d.best?.h.windDir, size: 16), Text(' ${d.day.windMax?.round() ?? '–'} km/h', style: const TextStyle(fontSize: 13.5))]),
          Text('${d.day.tMin?.round() ?? '–'}–${d.day.tMax?.round() ?? '–'}°', style: const TextStyle(fontSize: 13.5)),
          Row(mainAxisSize: MainAxisSize.min, children: [MoonIcon(d.moon.frac, size: 14, south: south), Text(' ${d.moon.tideType.split(' ').first}', style: const TextStyle(fontSize: 13))]),
          Container(height: 4, width: 60, decoration: BoxDecoration(color: d.score >= thr ? good : Colors.transparent, borderRadius: BorderRadius.circular(2))),
        ]),
      ),
    );
  }

  Widget _dayDetail(DaySummary d) {
    Widget kv(String k, String v) => SizedBox(
          width: 160,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: TextStyle(fontSize: 13, color: context.muted)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fmtDay(d.day.date), style: context.tt.headlineSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 10, children: [
              kv('Best window', d.window == null ? '—' : '${fmtTime(d.window!.start)}–${fmtTime(d.window!.end)}'),
              kv('Sunrise / set', '${fmtTime(d.day.sunrise)} / ${fmtTime(d.day.sunset)}'),
              kv('Max wind / gust', '${d.day.windMax?.round() ?? '–'} / ${d.day.gustMax?.round() ?? '–'} km/h'),
              kv('Rain', '${d.day.precipSum?.toStringAsFixed(1) ?? '0'} mm'),
              kv('UV max', d.day.uvMax?.toStringAsFixed(1) ?? '–'),
              kv('Moon', '${d.moon.name} · ${(d.moon.illum * 100).round()}%'),
            ]),
            const SizedBox(height: 10),
            Text('Tides', style: TextStyle(fontSize: 13, color: context.muted)),
            Text(d.tides.isEmpty ? 'No tide data' : d.tides.map((t) => '${t.high ? 'High' : 'Low'} ${fmtTime(t.time)}').join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(children: [
            SizedBox(height: 230, child: CustomPaint(size: Size.infinite, painter: _DayChart(d, context.muted, Theme.of(context).brightness == Brightness.dark))),
            Wrap(spacing: 14, children: [
              _legend(tideBlue, 'Tide height'), _legend(const Color(0xFF94A3AD), 'Wind km/h'), _legend(good, 'Fishing score'),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 38, dataRowMinHeight: 40, dataRowMaxHeight: 44, columnSpacing: 18,
            columns: const [
              DataColumn(label: Text('Time')), DataColumn(label: Text('Score')), DataColumn(label: Text('Weather')), DataColumn(label: Text('Wind')),
              DataColumn(label: Text('Gust'), numeric: true), DataColumn(label: Text('Rain')), DataColumn(label: Text('Swell')),
              DataColumn(label: Text('Tide')), DataColumn(label: Text('UV'), numeric: true), DataColumn(label: Text('hPa'), numeric: true),
            ],
            rows: [
              for (final x in d.hours)
                DataRow(cells: [
                  DataCell(Text(fmtTime(x.h.time))),
                  DataCell(Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: scoreColor(x.s.score), borderRadius: BorderRadius.circular(8)),
                    child: Text('${x.s.score}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  )),
                  DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(weatherOf(x.h.code, day: x.h.isDay).icon, size: 18, color: weatherOf(x.h.code, day: x.h.isDay).color),
                    Text(' ${x.h.temp?.round() ?? '–'}°'),
                  ])),
                  DataCell(Row(mainAxisSize: MainAxisSize.min, children: [WindArrow(x.h.windDir, size: 16), Text(' ${x.h.wind?.round() ?? '–'} ${compass(x.h.windDir)}')])),
                  DataCell(Text('${x.h.gust?.round() ?? '–'}')),
                  DataCell(Text('${(x.h.precip ?? 0) > 0 ? x.h.precip!.toStringAsFixed(1) : '–'}${x.h.precipProb != null ? ' · ${x.h.precipProb}%' : ''}')),
                  DataCell(Text(x.h.wave != null ? '${x.h.wave!.toStringAsFixed(1)} m' : '–')),
                  DataCell(Text(x.tide == null ? '–' : '${x.tide!.rising ? '↑' : '↓'} ${x.h.seaLevel?.toStringAsFixed(2) ?? ''}')),
                  DataCell(Text(x.h.uv?.toStringAsFixed(1) ?? '–')),
                  DataCell(Text('${x.h.pressure?.round() ?? '–'}')),
                ]),
            ],
          ),
        ),
      ),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 4, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 5), Text(t, style: const TextStyle(fontSize: 13)),
      ]);
}

class _DayChart extends CustomPainter {
  final DaySummary d;
  final Color muted;
  final bool dark;
  _DayChart(this.d, this.muted, this.dark);

  @override
  void paint(Canvas c, Size s) {
    final hrs = d.hours;
    if (hrs.length < 2) return;
    const l = 30.0, r = 12.0, t = 10.0, b = 22.0;
    final iw = s.width - l - r, ih = s.height - t - b;
    double x(int i) => l + i / (hrs.length - 1) * iw;
    final slot = iw / hrs.length;

    // Night shading + best window
    for (var i = 0; i < hrs.length; i++) {
      final ht = hrs[i].h.time;
      if (ht.isBefore(d.day.sunrise) || ht.isAfter(d.day.sunset)) {
        c.drawRect(Rect.fromLTWH(x(i) - slot / 2, t, slot + 1, ih), Paint()..color = (dark ? Colors.white : sea).withValues(alpha: .06));
      }
    }
    if (d.window != null) {
      final i0 = hrs.indexWhere((h) => !h.h.time.isBefore(d.window!.start));
      if (i0 >= 0) c.drawRect(Rect.fromLTWH(x(i0), t, iw / (hrs.length - 1) * 3, ih), Paint()..color = good.withValues(alpha: .14));
    }
    // Wind bars
    final wMax = math.max(30.0, hrs.map((h) => h.h.gust ?? 0).fold<double>(0, math.max));
    for (var i = 0; i < hrs.length; i++) {
      final hgt = (hrs[i].h.wind ?? 0) / wMax * ih * .6;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x(i) - math.max(2, slot - 3) / 2, t + ih - hgt, math.max(2, slot - 3), hgt), const Radius.circular(1.5)),
          Paint()..color = const Color(0xFF94A3AD).withValues(alpha: .55));
    }
    // Tide curve
    final tides = hrs.map((h) => h.h.seaLevel).whereType<double>().toList();
    if (tides.length > 1) {
      final mn = tides.reduce(math.min), mx = tides.reduce(math.max);
      double ty(double v) => t + ih - (v - mn) / ((mx - mn) == 0 ? 1 : (mx - mn)) * ih * .8 - ih * .1;
      final p = Path();
      var started = false;
      for (var i = 0; i < hrs.length; i++) {
        final v = hrs[i].h.seaLevel;
        if (v == null) continue;
        started ? p.lineTo(x(i), ty(v)) : p.moveTo(x(i), ty(v));
        started = true;
      }
      final fill = Path.from(p)..lineTo(x(hrs.length - 1), t + ih)..lineTo(x(0), t + ih)..close();
      c.drawPath(fill, Paint()..color = tideBlue.withValues(alpha: .16));
      c.drawPath(p, Paint()..color = tideBlue..style = PaintingStyle.stroke..strokeWidth = 2.5);
    }
    // Score line
    final sp = Path();
    for (var i = 0; i < hrs.length; i++) {
      final y = t + ih - hrs[i].s.score / 100 * ih;
      i == 0 ? sp.moveTo(x(i), y) : sp.lineTo(x(i), y);
    }
    c.drawPath(sp, Paint()..color = good..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
    // Ticks
    final narrow = s.width < 520;
    for (var i = 0; i < hrs.length; i += narrow ? 6 : 3) {
      _text(c, '${hrs[i].h.time.hour}h', Offset(x(i), s.height - 16), center: true);
    }
    _text(c, '100', const Offset(2, t - 2));
    _text(c, '0', Offset(2, t + ih - 12));
  }

  void _text(Canvas c, String s, Offset o, {bool center = false}) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: 11.5, color: muted)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, center ? o - Offset(tp.width / 2, 0) : o);
  }

  @override
  bool shouldRepaint(_DayChart o) => o.d != d || o.dark != dark;
}
