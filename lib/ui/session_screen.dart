import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/util.dart';
import '../data/models.dart';
import '../data/species.dart';
import '../services/achievements.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/conditions.dart';
import '../services/notifications.dart';
import '../services/store.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/fishing_fx.dart';
import 'widgets/scene.dart';

/// The running session, kept in settings so it survives the app being closed.
Doc? get activeSession => Store.instance.settings['session'] as Doc?;

Future<void> openSession(BuildContext context, Spot spot) async {
  if (activeSession == null) {
    await Store.instance.saveSettings({
      'session': {'spot': spot.toJson(), 'start': DateTime.now().millisecondsSinceEpoch, 'catches': <Doc>[], 'baitMin': 20, 'baitAt': null},
    });
  }
  if (context.mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SessionScreen()));
}

/// Live fishing mode: big buttons for wet hands, a bait timer and one-tap catch logging.
class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key});
  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  static const _alarmId = 'bait-timer';
  final store = Store.instance;
  Timer? _tick;
  Series? _series;
  bool _buzzed = false;

  Doc get _s => activeSession ?? const {};
  Spot get _spot => Spot.fromJson(Doc.from(_s['spot'] as Map));
  List<Doc> get _catches => [for (final c in (_s['catches'] as List?) ?? const []) Doc.from(c as Map)];

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    final spot = _spot;
    Api.instance.conditions(spot.pos, model: store.settings['model'] as String).then((c) {
      if (mounted) setState(() => _series = scoreSeries(c, spot.habitat));
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final at = _s['baitAt'] as num?;
    if (at != null && !_buzzed && DateTime.now().millisecondsSinceEpoch >= at) {
      _buzzed = true;
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
    }
    setState(() {});
  }

  Future<void> _update(Doc patch) => store.saveSettings({'session': {..._s, ...patch}});

  Future<void> _startBait(int minutes) async {
    _buzzed = false;
    final at = DateTime.now().add(Duration(minutes: minutes));
    await Notifications.instance.requestPermission();
    await _update({'baitMin': minutes, 'baitAt': at.millisecondsSinceEpoch});
    await store.put('reminders', {'id': _alarmId, 'type': 'custom', 'title': 'Check your bait', 'at': at.millisecondsSinceEpoch, 'spotName': _spot.name});
  }

  Future<void> _stopBait() async {
    await _update({'baitAt': null});
    if (store.get('reminders', _alarmId) != null) await store.remove('reminders', _alarmId);
  }

  Future<void> _fishOn() async {
    HapticFeedback.mediumImpact();
    final fish = speciesFor(_spot.habitat, country: AppState.instance.country);
    var id = fish.isEmpty ? species.first.id : fish.first.sp.id;
    var released = true;
    final length = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('What did you catch?', style: ctx.tt.headlineSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 118,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final sp in {...fish.map((f) => f.sp), ...species})
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true, selected: id == sp.id,
                      child: GestureDetector(
                        onTap: () => set(() => id = sp.id),
                        child: Container(
                          width: 150, clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(color: ctx.chip, borderRadius: BorderRadius.circular(16), border: Border.all(color: id == sp.id ? accent : ctx.chip, width: 3)),
                          child: Column(children: [FishPhotoImage(sp), Expanded(child: Center(child: Text(sp.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))))]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: length, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Length (cm), optional'))),
              const SizedBox(width: 10),
              FilterChip(label: const Text('Released'), selected: released, onSelected: (v) => set(() => released = v)),
            ]),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log catch')),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final cm = double.tryParse(length.text.replaceAll(',', '.'));
    final special = catchHighlights([...store.list('trips'), {'catches': _catches}], id, cm);
    await _update({
      'catches': [..._catches, {'speciesId': id, 'name': species.firstWhere((s) => s.id == id).name, 'length': cm == null ? '' : length.text.replaceAll(',', '.'), 'released': released, 'at': DateTime.now().millisecondsSinceEpoch}],
    });
    if (mounted) await celebrateCatch(context, speciesId: id, length: cm, newSpecies: special.newSpecies, personalBest: special.personalBest);
  }

  Future<void> _finish() async {
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End session?'),
        content: Text('${_catches.length} fish at ${_spot.name}. Saving adds it to your trip log, blanks included.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Discard')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep fishing')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save trip')),
        ],
      ),
    );
    if (save == null || !mounted) return;
    final started = DateTime.fromMillisecondsSinceEpoch((_s['start'] as num).toInt());
    if (save) {
      final now = _series?.hours.isEmpty ?? true ? null : _series!.hours[_series!.nowIndex()];
      await store.put('trips', {
        'date': fmtDate(started), 'spotName': _spot.name, 'catches': _catches,
        'gearIds': [for (final g in store.list('gear')) if (const ['Rod', 'Reel', 'Line'].contains(g['type'])) g['id']],
        'notes': 'Live session ${fmtTime(started)}–${fmtTime(DateTime.now())}${now == null ? '' : ', score ${now.s.score}${now.tide == null ? '' : ', ${now.tide!.state.toLowerCase()}'}'}',
      });
    }
    await _stopBait();
    if (!mounted) return;
    Navigator.of(context).pop();
    context.toast(save ? 'Trip saved to your log' : 'Session discarded');
    await store.saveSettings({'session': null});
  }

  @override
  Widget build(BuildContext context) {
    if (activeSession == null) return const Scaffold();
    final now = DateTime.now(), started = DateTime.fromMillisecondsSinceEpoch((_s['start'] as num).toInt());
    final spot = _spot, ser = _series;
    final live = ser == null || ser.hours.isEmpty ? null : ser.hours[ser.nowIndex()];
    final next = live?.tide?.next;
    final minutes = (_s['baitMin'] as num).toInt(), at = _s['baitAt'] as num?;
    final left = at == null ? null : Duration(milliseconds: at.toInt() - now.millisecondsSinceEpoch);
    final due = left != null && left.isNegative;
    const shade = [Shadow(blurRadius: 10, color: Color(0xAA042048))];

    return Scaffold(
      appBar: AppBar(title: const Text('Live session'), actions: [TextButton(onPressed: _finish, child: const Text('End'))]),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: SizedBox(
                height: 190,
                child: Stack(fit: StackFit.expand, children: [
                  SpotScene(spot.habitat, animate: true, light: live?.h.isDay == false ? SceneLight.night : SceneLight.day),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(spot.name, style: context.tt.headlineSmall?.copyWith(color: Colors.white, shadows: shade)),
                      Text('${fmtDuration(now.difference(started))} fishing', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, shadows: shade)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            if (live != null) ...[
              for (final w in live.s.warnings) WarnBox(w),
              Row(children: [
                _stat(context, '${live.s.score}', 'Score now'),
                _stat(context, '${live.h.wind?.round() ?? '–'}', 'Wind km/h'),
                _stat(context, next == null ? '–' : fmtDuration(next.time.difference(now)), next == null ? 'Tide' : 'to ${next.high ? 'high' : 'low'} tide'),
              ]),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  SizedBox.square(
                    dimension: 112,
                    child: CustomPaint(
                      painter: _TimerPainter(left == null ? 1 : (left.inMilliseconds / (minutes * 60000)).clamp(0, 1).toDouble(), due ? context.cs.error : accent, context.chip),
                      child: Center(
                        child: Text(left == null ? '$minutes min' : due ? 'Check' : '${two(left.inMinutes)}:${two(left.inSeconds % 60)}',
                            style: context.tt.titleLarge?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(due ? 'Time for fresh bait' : 'Bait timer', style: context.tt.titleLarge),
                      const SizedBox(height: 8),
                      if (at == null || due)
                        Wrap(spacing: 6, children: [for (final m in const [10, 20, 30]) ActionChip(label: Text('$m min'), onPressed: () => _startBait(m))])
                      else
                        Wrap(spacing: 6, children: [
                          ActionChip(label: const Text('Fresh bait on'), onPressed: () => _startBait(minutes)),
                          ActionChip(label: const Text('Stop'), onPressed: _stopBait),
                        ]),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 74,
              child: FilledButton.icon(onPressed: _fishOn, icon: const Icon(Icons.phishing, size: 30), label: Text('Fish on!', style: context.tt.headlineSmall?.copyWith(color: Colors.white))),
            ),
            const SizedBox(height: 14),
            if (_catches.isEmpty) Center(child: Text('Nothing yet. The next cast could be it.', style: TextStyle(color: context.muted)))
            else ...[
              Text('${_catches.length} caught', style: context.tt.titleLarge),
              for (final (i, c) in _catches.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox(width: 64, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FishPhotoImage(species.firstWhere((s) => s.id == c['speciesId'])))),
                  title: Text('${c['name']}${'${c['length']}'.isEmpty ? '' : ', ${c['length']} cm'}'),
                  subtitle: Text('${fmtTime(DateTime.fromMillisecondsSinceEpoch((c['at'] as num).toInt()))}${c['released'] == true ? ', released' : ''}'),
                  trailing: IconButton(tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () => _update({'catches': _catches..removeAt(i)})),
                ),
            ],
            const SizedBox(height: 10),
            Text('The bait alert also comes as a notification if you close the app. It can be a few minutes late when the phone is asleep.', style: TextStyle(color: context.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String big, String small) => Expanded(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(children: [FittedBox(child: Text(big, style: context.tt.headlineSmall)), Text(small, textAlign: TextAlign.center, style: TextStyle(color: context.muted, fontSize: 13))]),
          ),
        ),
      );
}

class _TimerPainter extends CustomPainter {
  final double left;
  final Color color, track;
  _TimerPainter(this.left, this.color, this.track);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(6, 6, s.width - 12, s.height - 12);
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 10..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, math.pi * 2, false, p..color = track);
    if (left > 0) c.drawArc(r, -math.pi / 2, math.pi * 2 * left, false, p..color = color);
    if (left == 0) c.drawArc(r, 0, math.pi * 2, false, p..color = color);
  }

  @override
  bool shouldRepaint(_TimerPainter o) => o.left != left || o.color != color;
}
