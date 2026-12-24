import 'package:flutter/material.dart';

import '../data/species.dart';
import '../services/achievements.dart';
import '../services/auth.dart';
import '../services/store.dart';
import 'account_screen.dart';
import 'dialogs.dart';
import 'theme.dart';
import 'widgets/common.dart';

const _badgeIcons = <String, IconData>{
  'first': Icons.phishing, 'regular': Icons.event_repeat, 'explorer': Icons.explore, 'collector': Icons.collections_bookmark, 'release': Icons.waves,
  'seventy': Icons.straighten, 'grit': Icons.sentiment_satisfied_alt, 'dex': Icons.emoji_events,
};

const _milestones = [1, 5, 10, 25, 50, 100, 250];

class GearScreen extends StatefulWidget {
  const GearScreen({super.key});
  @override
  State<GearScreen> createState() => _GearScreenState();
}

class _GearScreenState extends State<GearScreen> {
  int _tab = 0;
  final store = Store.instance;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, AuthService.instance]),
      builder: (context, _) {
        final gear = store.list('gear');
        final trips = store.list('trips')..sort((a, b) => (b['date'] ?? '').compareTo(a['date'] ?? ''));
        final allCatch = [for (final t in trips) ...((t['catches'] as List?) ?? [])];
        final speciesCount = allCatch.map((c) => c['speciesId']).toSet().length;
        final spotCount = <String, int>{};
        for (final t in trips) {
          spotCount[t['spotName'] ?? ''] = (spotCount[t['spotName'] ?? ''] ?? 0) + 1;
        }
        final fav = spotCount.entries.isEmpty ? null : (spotCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
        final u = AuthService.instance.user;

        return ListView(padding: EdgeInsets.symmetric(horizontal: context.wide ? 32 : 16, vertical: 20), children: [
          Row(children: [
            CircleAvatar(
              radius: 32, backgroundColor: sea,
              backgroundImage: u?.photoURL != null ? NetworkImage(u!.photoURL!) : null,
              child: u?.photoURL == null ? Text(((u?.displayName ?? '').isEmpty ? 'A' : u!.displayName!)[0].toUpperCase(), style: context.tt.headlineMedium?.copyWith(color: Colors.white)) : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u?.displayName ?? 'Angler profile', style: context.tt.headlineMedium),
                Text(store.isCloud ? 'Synced to your account' : 'Guest: saved on this device only', style: TextStyle(color: context.muted)),
              ]),
            ),
          ]),
          if (u == null) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => openAccount(context), child: Text(AuthService.instance.available ? 'Create account or sign in' : 'Back up my data'))),
          const SizedBox(height: 12),
          Row(children: [
            for (final (n, l) in [(trips.length, 'Trips'), (allCatch.length, 'Fish'), (speciesCount, 'Species'), (gear.length, 'Gear')])
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(color: sea, borderRadius: BorderRadius.circular(14)),
                  child: Column(children: [
                    Text('$n', style: context.tt.headlineMedium?.copyWith(color: Colors.white, height: 1)),
                    Text(l, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ]),
                ),
              ),
          ]),
          if (fav != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text.rich(TextSpan(children: [const TextSpan(text: 'Favourite spot: '), TextSpan(text: fav, style: const TextStyle(fontWeight: FontWeight.w700))]))),
          const SizedBox(height: 14),
          SegmentedButton<int>(
            segments: const [ButtonSegment(value: 0, label: Text('My gear')), ButtonSegment(value: 1, label: Text('Trip log')), ButtonSegment(value: 2, label: Text('Fish-dex'))],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          const SizedBox(height: 14),
          if (_tab == 0) ..._gearList(gear, trips) else if (_tab == 1) ..._tripList(trips, gear) else ...[_badges(trips), _dex(allCatch)],
        ]);
      },
    );
  }

  List<Widget> _gearList(List<Doc> gear, List<Doc> trips) {
    final add = Align(alignment: Alignment.centerRight, child: FilledButton.icon(onPressed: () => gearDialog(context), icon: const Icon(Icons.add), label: const Text('Add gear')));
    if (gear.isEmpty) {
      return [_empty('Add your rod, reel and line — every trip you log adds to their history.'), const SizedBox(height: 12), add];
    }
    return [
      add,
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / 300).floor().clamp(1, 4);
        final w = (c.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final g in gear) SizedBox(width: w, child: _gearCard(g, trips))]);
      }),
    ];
  }

  Widget _gearCard(Doc g, List<Doc> trips) {
    final used = trips.where((t) => ((t['gearIds'] as List?) ?? []).contains(g['id'])).toList();
    final catches = [for (final t in used) ...((t['catches'] as List?) ?? [])];
    Map? biggest;
    for (final c in catches) {
      if ((double.tryParse('${c['length']}') ?? 0) > (double.tryParse('${biggest?['length']}') ?? 0)) biggest = c;
    }
    final last = used.map((t) => t['date'] as String).fold<String>('', (m, d) => d.compareTo(m) > 0 ? d : m);
    final n = used.length;
    final next = _milestones.firstWhere((m) => m > n, orElse: () => n + 1);
    final prev = _milestones.lastWhere((m) => m <= n, orElse: () => 0);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => gearDialog(context, g),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: context.chip, borderRadius: BorderRadius.circular(10)),
                child: Icon(gearTypes[g['type']] ?? Icons.star_outline, color: sea2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g['name'] ?? '', style: context.tt.titleLarge),
                  Text([g['type'], g['brand'], g['spec']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), style: TextStyle(color: context.muted, fontSize: 13.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 4, children: [
              Text.rich(TextSpan(children: [TextSpan(text: '$n', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: n == 1 ? ' trip' : ' trips')])),
              Text.rich(TextSpan(children: [TextSpan(text: '${catches.length}', style: const TextStyle(fontWeight: FontWeight.w700)), const TextSpan(text: ' fish')])),
              if (biggest != null) Text.rich(TextSpan(children: [const TextSpan(text: 'Best '), TextSpan(text: '${biggest['length']} cm', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' ${biggest['name']}')])),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: (n - prev) / (next - prev), minHeight: 8, color: accent, backgroundColor: context.chip),
            ),
            const SizedBox(height: 6),
            Text('${last.isEmpty ? 'Not used yet' : 'Last out $last'} · ${next - n} to $next-trip badge', style: TextStyle(color: context.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _tripList(List<Doc> trips, List<Doc> gear) {
    final names = {for (final g in gear) g['id']: g['name']};
    return [
      Align(alignment: Alignment.centerRight, child: FilledButton.icon(onPressed: () => tripDialog(context), icon: const Icon(Icons.add), label: const Text('Log trip'))),
      const SizedBox(height: 12),
      if (trips.isEmpty) _empty('No trips yet. Log one after your next session.'),
      for (final t in trips)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(10),
              onTap: () => tripDialog(context, trip: t),
              leading: Container(
                width: 54, height: 58,
                decoration: BoxDecoration(color: sea, borderRadius: BorderRadius.circular(12)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${DateTime.parse(t['date']).day}', style: context.tt.headlineSmall?.copyWith(color: Colors.white, height: 1)),
                  Text(['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][DateTime.parse(t['date']).month - 1], style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                ]),
              ),
              title: Text(t['spotName'] ?? 'Unnamed spot', style: context.tt.titleLarge),
              subtitle: Text(
                '${((t['catches'] as List?) ?? []).length} fish${((t['catches'] as List?) ?? []).isEmpty ? '' : ': ${(t['catches'] as List).map((c) => '${c['name']}${'${c['length'] ?? ''}'.isNotEmpty ? ' ${c['length']}cm' : ''}').join(', ')}'}\n'
                '${((t['gearIds'] as List?) ?? []).map((id) => names[id]).whereType<String>().join(', ').ifEmpty('No gear linked')}',
              ),
            ),
          ),
        ),
    ];
  }

  Widget _dex(List allCatch) {
    final caught = <String, ({int n, double best})>{};
    for (final c in allCatch) {
      final cur = caught[c['speciesId']];
      final len = double.tryParse('${c['length']}') ?? 0;
      caught[c['speciesId']] = (n: (cur?.n ?? 0) + 1, best: (cur?.best ?? 0) > len ? cur!.best : len);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${caught.length}/${species.length} species caught. Tap a fish for its photo, bait and rules.', style: TextStyle(color: context.muted)),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / 170).floor().clamp(2, 6);
        final w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final sp in species)
            SizedBox(
              width: w,
              child: Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: caught.containsKey(sp.id) ? good : context.chip, width: caught.containsKey(sp.id) ? 3 : 1.5)),
                child: InkWell(
                  onTap: () => _openFish(sp),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Stack(children: [
                      FishPhotoImage(sp),
                      if (caught.containsKey(sp.id)) const Positioned(top: 6, right: 6, child: CircleAvatar(radius: 13, backgroundColor: good, child: Icon(Icons.check, size: 18, color: Colors.white))),
                    ]),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(sp.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                        Text(caught.containsKey(sp.id) ? '${caught[sp.id]!.n} caught, best ${caught[sp.id]!.best.round()} cm' : 'Not caught yet', style: TextStyle(fontSize: 13, color: context.muted)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
        ]);
      }),
    ]);
  }

  Widget _badges(List<Doc> trips) {
    final all = badgesFor(trips);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Badges, ${all.where((b) => b.earned).length} of ${all.length}', style: context.tt.titleLarge),
        const SizedBox(height: 8),
        SizedBox(
          height: 132,
          child: ListView.separated(
            scrollDirection: Axis.horizontal, itemCount: all.length, separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final b = all[i];
              return Container(
                width: 124, padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: b.earned ? const Color(0xFFE0A800) : context.chip, width: 2)),
                child: Column(children: [
                  CircleAvatar(radius: 19, backgroundColor: b.earned ? const Color(0xFFFFD75E) : context.chip, child: Icon(_badgeIcons[b.id], color: b.earned ? const Color(0xFF3B2D00) : context.muted)),
                  const SizedBox(height: 6),
                  Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(b.earned ? 'Earned' : b.how, maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.15, color: context.muted)),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _openFish(Species sp) {
    final month = DateTime.now().month;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true, showDragHandle: true, useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        child: FishCard(SpeciesMatch(sp, 1, sp.months.contains(month), sp.closed.contains(month)), showLikelihood: false),
      ),
    );
  }

  Widget _empty(String text) => Card(child: Padding(padding: const EdgeInsets.all(28), child: Text(text, textAlign: TextAlign.center)));
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
