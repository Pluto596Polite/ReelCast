import 'package:latlong2/latlong.dart';
import 'package:flutter/material.dart';

import '../core/util.dart';
import '../data/species.dart';
import '../services/app_state.dart';
import '../services/auth.dart';
import '../services/notifications.dart';
import '../services/store.dart';
import 'theme.dart';

Future<T?> _sheet<T>(BuildContext context, String title, Widget Function(BuildContext, StateSetter) body) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: StatefulBuilder(
          builder: (ctx, set) => SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: ctx.tt.headlineSmall),
              const SizedBox(height: 12),
              body(ctx, set),
            ]),
          ),
        ),
      ),
    ),
  );
}

const gearTypes = <String, IconData>{
  'Rod': Icons.phishing,
  'Reel': Icons.album_outlined,
  'Line': Icons.gesture,
  'Lure': Icons.set_meal_outlined,
  'Tackle box': Icons.inventory_2_outlined,
  'Net': Icons.grid_on,
  'Other': Icons.star_outline,
};

Future<void> gearDialog(BuildContext context, [Doc? g]) {
  final name = TextEditingController(text: g?['name']), brand = TextEditingController(text: g?['brand']);
  final spec = TextEditingController(text: g?['spec']), notes = TextEditingController(text: g?['notes']);
  var type = (g?['type'] as String?) ?? 'Rod';
  return _sheet(context, g == null ? 'Add gear' : 'Edit gear', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          initialValue: type,
          items: [for (final t in gearTypes.keys) DropdownMenuItem(value: t, child: Row(children: [Icon(gearTypes[t], size: 18), const SizedBox(width: 8), Text(t)]))],
          onChanged: (v) => set(() => type = v!),
          decoration: const InputDecoration(labelText: 'Type'),
        ),
        const SizedBox(height: 10),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name', hintText: 'Light spinning rod')),
        const SizedBox(height: 10),
        TextField(controller: brand, decoration: const InputDecoration(labelText: 'Brand / model')),
        const SizedBox(height: 10),
        TextField(controller: spec, decoration: const InputDecoration(labelText: 'Spec', hintText: '2.7 m, 10–30 g · 4000 · 0.30 mm')),
        const SizedBox(height: 10),
        TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
        const SizedBox(height: 16),
        Row(children: [
          if (g != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFE5484D)),
              onPressed: () { Store.instance.remove('gear', g['id']); Navigator.pop(ctx); },
              child: const Text('Delete'),
            ),
          const Spacer(),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              Store.instance.put('gear', {...?g, 'type': type, 'name': name.text.trim(), 'brand': brand.text.trim(), 'spec': spec.text.trim(), 'notes': notes.text.trim()});
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ]),
      ]));
}

Future<void> tripDialog(BuildContext context, {Doc? trip, String? spotName}) {
  final store = Store.instance;
  final gear = store.list('gear');
  var date = trip == null ? DateTime.now() : DateTime.parse(trip['date']);
  final spot = TextEditingController(text: trip?['spotName'] ?? spotName ?? '');
  final notes = TextEditingController(text: trip?['notes']);
  // Default: link the rods, reels and line you own — what most trips use.
  final picked = <String>{...((trip?['gearIds'] as List?)?.cast<String>() ?? gear.where((g) => ['Rod', 'Reel', 'Line'].contains(g['type'])).map((g) => g['id'] as String))};
  final catches = <Map<String, dynamic>>[for (final c in (trip?['catches'] as List?) ?? []) Map<String, dynamic>.from(c)];
  final spotNames = {...store.list('spots').map((s) => s['name'] as String), ...AppState.instance.spots.take(40).map((s) => s.name)}.toList();

  return _sheet(context, trip == null ? 'Log a trip' : 'Edit trip', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.event),
          label: Text(fmtDay(date)),
          onPressed: () async {
            final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2015), lastDate: DateTime.now().add(const Duration(days: 365)));
            if (d != null) set(() => date = d);
          },
        ),
        const SizedBox(height: 10),
        Autocomplete<String>(
          initialValue: TextEditingValue(text: spot.text),
          optionsBuilder: (v) => spotNames.where((n) => n.toLowerCase().contains(v.text.toLowerCase())),
          onSelected: (v) => spot.text = v,
          fieldViewBuilder: (c, ctrl, focus, submit) => TextField(controller: ctrl, focusNode: focus, onChanged: (v) => spot.text = v, decoration: const InputDecoration(labelText: 'Spot')),
        ),
        const SizedBox(height: 14),
        Text('Gear used', style: ctx.tt.titleMedium),
        if (gear.isEmpty) Text('Add gear in the Gear tab to track its trips.', style: TextStyle(color: ctx.muted)),
        for (final g in gear)
          CheckboxListTile(
            dense: true, contentPadding: EdgeInsets.zero, value: picked.contains(g['id']),
            secondary: Icon(gearTypes[g['type']] ?? Icons.star_outline),
            title: Text(g['name'] ?? ''),
            onChanged: (v) => set(() => v! ? picked.add(g['id']) : picked.remove(g['id'])),
          ),
        const SizedBox(height: 8),
        Text('Catches', style: ctx.tt.titleMedium),
        for (var i = 0; i < catches.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: catches[i]['speciesId'] as String? ?? species.first.id,
                  items: [for (final s in species) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis)), const DropdownMenuItem(value: 'other', child: Text('Other'))],
                  onChanged: (v) => catches[i]['speciesId'] = v,
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 70,
                child: TextFormField(
                  initialValue: catches[i]['length']?.toString() ?? '',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'cm'),
                  onChanged: (v) => catches[i]['length'] = v,
                ),
              ),
              Tooltip(
                message: 'Released',
                child: Checkbox(value: catches[i]['released'] == true, onChanged: (v) => set(() => catches[i]['released'] = v)),
              ),
              IconButton(onPressed: () => set(() => catches.removeAt(i)), icon: const Icon(Icons.close, size: 18)),
            ]),
          ),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => set(() => catches.add({'speciesId': species.first.id, 'length': '', 'released': false})), icon: const Icon(Icons.add), label: const Text('Add fish'))),
        TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes', hintText: 'Bait that worked, tide, conditions…')),
        const SizedBox(height: 16),
        Row(children: [
          if (trip != null)
            TextButton(style: TextButton.styleFrom(foregroundColor: const Color(0xFFE5484D)), onPressed: () { store.remove('trips', trip['id']); Navigator.pop(ctx); }, child: const Text('Delete')),
          const Spacer(),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              if (spot.text.trim().isEmpty) return;
              final rows = [
                for (final c in catches)
                  {...c, 'speciesId': c['speciesId'] ?? species.first.id, 'name': species.where((s) => s.id == c['speciesId']).firstOrNull?.name ?? 'Other'}
              ];
              store.put('trips', {...?trip, 'date': fmtDate(date), 'spotName': spot.text.trim(), 'gearIds': picked.toList(), 'catches': rows, 'notes': notes.text.trim()});
              Navigator.pop(ctx);
              context.toast('Trip saved — ${picked.length} gear item(s) +1 trip');
            },
            child: const Text('Save trip'),
          ),
        ]),
      ]));
}

Future<void> reminderDialog(BuildContext context, {String title = '', String type = 'custom', String? spotName, DateTime? at}) {
  final t = TextEditingController(text: title);
  var when = at ?? DateTime.now().add(const Duration(days: 1));
  return _sheet(context, type == 'pack' ? 'Packing reminder' : 'New reminder', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: t, decoration: const InputDecoration(labelText: 'Remind me to…')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(fmtDay(when)),
              onPressed: () async {
                final d = await showDatePicker(context: ctx, initialDate: when, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
                if (d != null) set(() => when = DateTime(d.year, d.month, d.day, when.hour, when.minute));
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(fmtTime(when)),
              onPressed: () async {
                final tm = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(when));
                if (tm != null) set(() => when = DateTime(when.year, when.month, when.day, tm.hour, tm.minute));
              },
            ),
          ),
        ]),
        if (type == 'pack') Padding(padding: const EdgeInsets.only(top: 8), child: Text('Pair it with your packing checklist in the Plan tab.', style: TextStyle(color: ctx.muted))),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () async {
              if (t.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await Notifications.instance.requestPermission();
              await Store.instance.put('reminders', {'type': type, 'title': t.text.trim(), 'at': when.millisecondsSinceEpoch, 'spotName': spotName ?? ''});
              if (context.mounted) context.toast('Reminder set for ${fmtDay(when)} ${fmtTime(when)}');
            },
            child: const Text('Save reminder'),
          ),
        ]),
      ]));
}

Future<void> addSpotDialog(BuildContext context, LatLng p) {
  final name = TextEditingController(), note = TextEditingController();
  var hab = 'rock';
  return _sheet(context, 'Add a fishing spot', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)} — long-press the map to drop a pin exactly.', style: TextStyle(color: ctx.muted, fontSize: 13.5)),
        const SizedBox(height: 10),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Spot name')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: hab,
          items: [for (final e in habitats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => hab = v!,
          decoration: const InputDecoration(labelText: 'Type of water'),
        ),
        const SizedBox(height: 10),
        TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: 'Notes', hintText: 'Access, parking, best tide…')),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              Store.instance.put('spots', {'name': name.text.trim(), 'habitat': hab, 'note': note.text.trim(), 'lat': p.latitude, 'lng': p.longitude});
              Navigator.pop(ctx);
            },
            child: const Text('Save spot'),
          ),
        ]),
      ]));
}

Future<void> accountDialog(BuildContext context) {
  final auth = AuthService.instance;
  if (!auth.available) {
    return _sheet(context, 'Accounts not connected yet', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('You\'re in guest mode — gear, trips and reminders are saved on this device.'),
          const SizedBox(height: 8),
          const Text('To turn on Apple / Google sign-in and sync across phone, iPad and Mac, run `flutterfire configure` (see README) and rebuild.'),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ]));
  }
  final u = auth.user;
  if (u != null) {
    return _sheet(context, u.displayName ?? 'Angler', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${u.email ?? ''} · via ${u.providerData.map((p) => p.providerId.replaceAll('.com', '')).join(', ')}', style: TextStyle(color: ctx.muted)),
          const SizedBox(height: 8),
          const Text('Your data syncs to your account on every device.'),
          const SizedBox(height: 16),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE5484D)),
            onPressed: () async { await auth.signOut(); if (ctx.mounted) Navigator.pop(ctx); },
            child: const Text('Sign out'),
          ),
        ]));
  }
  final email = TextEditingController(), pass = TextEditingController();
  var busy = false;
  Future<void> run(BuildContext ctx, StateSetter set, Future<void> Function() fn) async {
    set(() => busy = true);
    try {
      await fn();
      if (ctx.mounted) Navigator.pop(ctx);
    } catch (e) {
      if (ctx.mounted) ctx.toast(AuthService.friendly(e));
    } finally {
      if (ctx.mounted) set(() => busy = false);
    }
  }

  return _sheet(context, 'Sign in to ReelCast', (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Sync your gear, trips and reminders on every device.', style: TextStyle(color: ctx.muted)),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white),
          onPressed: busy ? null : () => run(ctx, set, auth.signInWithApple),
          icon: const Icon(Icons.apple), label: const Text('Continue with Apple'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : () => run(ctx, set, auth.signInWithGoogle),
          icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF4285F4), fontSize: 18)),
          label: const Text('Continue with Google'),
        ),
        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Row(children: [Expanded(child: Divider()), Text('  or email  '), Expanded(child: Divider())])),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Email')),
        const SizedBox(height: 10),
        TextField(controller: pass, obscureText: true, autofillHints: const [AutofillHints.password], decoration: const InputDecoration(labelText: 'Password (6+ characters)')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton(onPressed: busy ? null : () => run(ctx, set, () => auth.signInWithEmail(email.text.trim(), pass.text)), child: const Text('Sign in'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: busy ? null : () => run(ctx, set, () => auth.signInWithEmail(email.text.trim(), pass.text, create: true)), child: const Text('Create account'))),
        ]),
        TextButton(
          onPressed: () async {
            if (email.text.trim().isEmpty) return ctx.toast('Enter your email first');
            try {
              await auth.resetPassword(email.text.trim());
              if (ctx.mounted) ctx.toast('Reset email sent');
            } catch (e) {
              if (ctx.mounted) ctx.toast(AuthService.friendly(e));
            }
          },
          child: const Text('Forgot password?'),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Continue as guest')),
      ]));
}
