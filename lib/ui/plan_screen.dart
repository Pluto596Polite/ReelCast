import 'package:flutter/material.dart';

import '../core/util.dart';
import '../services/api.dart';
import '../services/app_state.dart';
import '../services/conditions.dart';
import '../services/notifications.dart';
import '../services/store.dart';
import 'dialogs.dart';
import 'theme.dart';
import 'widgets/common.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  final st = AppState.instance;
  final store = Store.instance;
  Future<({String name, String key, List<DaySummary> days})>? _best;
  String _bestKey = '';
  final _newItem = TextEditingController();
  String _newGroup = 'Tackle';
  bool _syncing = false;

  void _ensureBest() {
    final s = st.selected;
    final name = s?.name ?? 'your area';
    final pos = s?.pos ?? st.center;
    final model = store.settings['model'] as String;
    final key = '${pos.latitude.toStringAsFixed(2)},${pos.longitude.toStringAsFixed(2)},$model';
    if (key == _bestKey && _best != null) return;
    _bestKey = key;
    _best = Api.instance.conditions(pos, model: model).then((c) {
      final days = scoreSeries(c, s?.habitat ?? 'mixed').days.take(7).toList();
      final r = (name: name, key: key, days: days);
      _syncAuto(r);
      return r;
    });
  }

  /// Auto-reminders the evening before each good day (deduplicated per spot+date).
  Future<void> _syncAuto(({String name, String key, List<DaySummary> days}) b) async {
    if (_syncing || store.settings['autoBestDays'] != true) return;
    _syncing = true;
    final thr = (store.settings['bestDayThreshold'] as num).toInt();
    final existing = store.list('reminders').where((r) => r['auto'] == true).map((r) => r['autoKey']).toSet();
    var created = 0;
    for (final d in b.days) {
      final key = d.day.key; // one auto-reminder per day, whichever spot set it
      if (d.score < thr || existing.contains(key)) continue;
      final eve = DateTime(d.day.date.year, d.day.date.month, d.day.date.day, 18).subtract(const Duration(days: 1));
      if (eve.isBefore(DateTime.now())) continue;
      await store.put('reminders', {
        'type': 'bestday', 'auto': true, 'autoKey': key, 'at': eve.millisecondsSinceEpoch, 'spotName': b.name,
        'title': 'Tomorrow looks good: ${b.name} (${d.score}/100)${d.window != null ? ' — best ${fmtTime(d.window!.start)}' : ''}',
      }, silent: true);
      created++;
    }
    _syncing = false;
    if (created > 0) store.touch();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([st, store]),
      builder: (context, _) {
        _ensureBest();
        final thr = (store.settings['bestDayThreshold'] as num).toInt();
        final now = DateTime.now().millisecondsSinceEpoch;
        final reminders = store.list('reminders').where((r) => (r['at'] as num) > now - 3600e3).toList()
          ..sort((a, b) => (a['at'] as num).compareTo(b['at'] as num));
        final items = store.list('checklist')..sort((a, b) => '${a['group']}${a['label']}'.compareTo('${b['group']}${b['label']}'));
        final groups = items.map((i) => i['group'] as String).toSet().toList();
        final packed = items.where((i) => i['checked'] == true).length;

        return ListView(padding: EdgeInsets.symmetric(horizontal: context.wide ? 32 : 16, vertical: 20), children: [
          Text('Plan your trip', style: context.tt.headlineLarge),
          const SizedBox(height: 12),
          _card(children: [
            FutureBuilder(
              future: _best,
              builder: (context, snap) {
                final b = snap.data;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('Best fishing days', style: context.tt.headlineSmall)),
                    if (b != null) Text('for ${b.name}', style: TextStyle(color: context.muted, fontSize: 13.5)),
                  ]),
                  const SizedBox(height: 10),
                  if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator()
                  else if (b == null) const WarnBox('Forecast unavailable offline.')
                  else
                    LayoutBuilder(builder: (context, c) {
                      final perRow = c.maxWidth > 560 ? 7 : 4;
                      final w = (c.maxWidth - (perRow - 1) * 6) / perRow;
                      return Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final d in b.days)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => reminderDialog(context,
                                type: 'bestday', title: 'Good fishing — ${b.name} (${d.score})', spotName: b.name,
                                at: d.window?.start.subtract(const Duration(hours: 2)) ?? DateTime(d.day.date.year, d.day.date.month, d.day.date.day, 6)),
                            child: Container(
                              width: w,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: d.score >= thr ? good.withValues(alpha: .1) : null,
                                border: Border.all(color: d.score >= thr ? good : context.chip, width: 1.5),
                              ),
                              child: Column(children: [
                                Text('${weekdays[d.day.date.weekday - 1]} ${d.day.date.day}', style: const TextStyle(fontSize: 13)),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: scoreColor(d.score), borderRadius: BorderRadius.circular(8)),
                                  child: Text('${d.score}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                                ),
                                const SizedBox(height: 4),
                                Text(d.window != null ? fmtTime(d.window!.start) : '—', style: const TextStyle(fontSize: 12.5)),
                              ]),
                            ),
                          ),
                      ]);
                    }),
                ]);
              },
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: store.settings['autoBestDays'] == true,
              onChanged: (v) async {
                if (v) await Notifications.instance.requestPermission();
                await store.saveSettings({'autoBestDays': v});
                _bestKey = '';
              },
              title: const Text('Auto-remind me the evening before every good day'),
            ),
            Row(children: [
              const Text('Good day = score ≥ '),
              DropdownButton<int>(
                value: thr,
                items: [for (var v = 50; v <= 90; v += 5) DropdownMenuItem(value: v, child: Text('$v'))],
                onChanged: (v) => store.saveSettings({'bestDayThreshold': v}),
              ),
            ]),
            Text('Reminders are real phone notifications — they fire even when ReelCast is closed.', style: TextStyle(color: context.muted, fontSize: 13)),
          ]),
          _card(children: [
            Row(children: [
              Expanded(child: Text('Reminders', style: context.tt.headlineSmall)),
              TextButton.icon(onPressed: () => reminderDialog(context, type: 'pack', title: 'Pack your fishing gear'), icon: const Icon(Icons.backpack_outlined), label: const Text('Packing')),
              TextButton.icon(onPressed: () => reminderDialog(context), icon: const Icon(Icons.add_alarm), label: const Text('Custom')),
            ]),
            if (reminders.isEmpty) Text('No reminders yet. Tap a good day above or add one.', style: TextStyle(color: context.muted)),
            for (final r in reminders)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(r['type'] == 'pack' ? Icons.backpack_outlined : r['type'] == 'bestday' ? Icons.phishing : Icons.alarm),
                title: Text(r['title'] ?? ''),
                subtitle: Text('${fmtDay(DateTime.fromMillisecondsSinceEpoch((r['at'] as num).toInt()))} ${fmtTime(DateTime.fromMillisecondsSinceEpoch((r['at'] as num).toInt()))}'
                    '${(r['spotName'] ?? '').toString().isNotEmpty ? ' · ${r['spotName']}' : ''}'),
                trailing: IconButton(icon: const Icon(Icons.close), tooltip: 'Delete', onPressed: () => store.remove('reminders', r['id'])),
              ),
          ]),
          _card(children: [
            Row(children: [
              Expanded(child: Text('Packing checklist', style: context.tt.headlineSmall)),
              Text('$packed/${items.length}', style: TextStyle(color: context.muted)),
              TextButton(
                onPressed: () async {
                  for (final i in items.where((i) => i['checked'] == true)) {
                    await store.put('checklist', {...i, 'checked': false}, silent: true);
                  }
                  store.touch();
                },
                child: const Text('Uncheck all'),
              ),
            ]),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: items.isEmpty ? 0 : packed / items.length, minHeight: 10, color: accent, backgroundColor: context.chip)),
            for (final g in groups) ...[
              Padding(padding: const EdgeInsets.only(top: 14, bottom: 2), child: Text(g, style: context.tt.titleLarge)),
              for (final i in items.where((i) => i['group'] == g))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, dense: true,
                  value: i['checked'] == true,
                  onChanged: (v) => store.put('checklist', {...i, 'checked': v}),
                  title: Text(i['label'] ?? '', style: TextStyle(decoration: i['checked'] == true ? TextDecoration.lineThrough : null, color: i['checked'] == true ? context.muted : null)),
                  secondary: IconButton(icon: const Icon(Icons.close, size: 18), tooltip: 'Remove', onPressed: () => store.remove('checklist', i['id'])),
                ),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _newItem, decoration: const InputDecoration(hintText: 'Add an item…'), onSubmitted: (_) => _add())),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _newGroup,
                items: [for (final g in ['Tackle', 'Bait', 'Tools', 'Legal', 'Safety', 'Comfort', 'Other']) DropdownMenuItem(value: g, child: Text(g))],
                onChanged: (v) => setState(() => _newGroup = v!),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _add, child: const Text('Add')),
            ]),
          ]),
        ]);
      },
    );
  }

  void _add() {
    if (_newItem.text.trim().isEmpty) return;
    store.put('checklist', {'label': _newItem.text.trim(), 'group': _newGroup, 'checked': false});
    _newItem.clear();
  }

  Widget _card({required List<Widget> children}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))),
      );
}
