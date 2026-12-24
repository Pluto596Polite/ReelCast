// Data layer: Firestore per signed-in user, on-device storage for guests.
// Same API either way, so screens never care which backend is live.
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/util.dart';

typedef Doc = Map<String, dynamic>;

class Store extends ChangeNotifier {
  Store._();
  static final instance = Store._();

  static const collections = ['gear', 'trips', 'reminders', 'spots', 'checklist', 'plans'];
  static const _defaults = <String, dynamic>{
    'model': 'best_match', 'autoBestDays': true, 'bestDayThreshold': 65,
    'sessionHours': 3, 'nightFishing': false, 'skipRocks': true, 'avoidSpots': ['seed-swartkops'],
    'mapStyle': 'auto', 'seaMarks': false, 'weatherStrip': true, 'spotLabels': true,
  };

  final Map<String, Map<String, Doc>> _data = {for (final c in collections) c: {}};
  Doc _settings = {..._defaults};
  String? _uid;
  FirebaseFirestore? _fs;
  SharedPreferences? _prefs;

  bool get isCloud => _uid != null;
  Doc get settings => _settings;

  List<Doc> list(String col) {
    final l = _data[col]!.values.toList();
    l.sort((a, b) => ((b['updatedAt'] ?? 0) as num).compareTo((a['updatedAt'] ?? 0) as num));
    return l;
  }

  Doc? get(String col, String id) => _data[col]![id];

  Future<void> useLocal() async {
    await _stopSync();
    _uid = null;
    _prefs ??= await SharedPreferences.getInstance();
    for (final c in collections) {
      final raw = _prefs!.getString('data:$c');
      final items = raw == null ? <dynamic>[] : jsonDecode(raw) as List;
      _data[c] = {for (final d in items) (d as Map)['id'] as String: Doc.from(d)};
    }
    final s = _prefs!.getString('settings');
    _settings = {..._defaults, if (s != null) ...jsonDecode(s) as Map<String, dynamic>};
    await _seedChecklist();
    notifyListeners();
  }

  /// Switch to the signed-in user's cloud data; carries guest data across once.
  Future<int> useCloud(String uid) async {
    _prefs ??= await SharedPreferences.getInstance();
    await _stopSync();
    final guest = {for (final c in collections) c: _readLocal(c)};
    _uid = uid;
    _fs = FirebaseFirestore.instance;
    for (final c in collections) {
      _data[c] = {};
    }
    _settings = {..._defaults};

    // Offline this falls back to the copy cached on the device, which may be empty or old.
    var online = true;
    final names = [...collections, 'meta'];
    final loaded = await Future.wait(names.map(_fetch));
    if (_uid != uid) return 0; // Signed out or switched account meanwhile.
    for (final (i, (docs, fresh)) in loaded.indexed) {
      online = online && fresh;
      if (names[i] == 'meta') {
        _settings = {..._defaults, ...?docs['settings']};
      } else {
        _data[names[i]] = docs;
      }
    }

    var moved = 0;
    if (online) {
      final batch = _fs!.batch(); // A few hundred items at most: guest data lives on one phone.
      for (final c in collections) {
        for (final d in guest[c]!) {
          final isDefaultItem = c == 'checklist' && _settings['checklistSeeded'] == true;
          final isRegenerated = c == 'reminders' && d['auto'] == true; // Good-day alerts are rebuilt per device.
          if (_data[c]!.containsKey(d['id']) || isDefaultItem || isRegenerated) continue;
          batch.set(_user.collection(c).doc(d['id'] as String), d);
          _data[c]![d['id'] as String] = d;
          if (c != 'checklist') moved++;
        }
      }
      await batch.commit();
      for (final c in collections) {
        await _prefs!.remove('data:$c'); // Only after everything is safely in the account.
      }
      if (_data['checklist']!.isNotEmpty && _settings['checklistSeeded'] != true) await saveSettings({'checklistSeeded': true});
      await _seedChecklist();
    }
    _startSync(uid);
    notifyListeners();
    return moved;
  }

  DocumentReference<Doc> get _user => _fs!.collection('users').doc(_uid);

  Future<(Map<String, Doc>, bool)> _fetch(String col) async {
    Map<String, Doc> read(QuerySnapshot<Doc> s) => {for (final d in s.docs) d.id: d.data()};
    try {
      final s = await _user.collection(col).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 6));
      return (read(s), true);
    } catch (_) {
      try {
        return (read(await _user.collection(col).get(const GetOptions(source: Source.cache))), false);
      } catch (_) {
        return (<String, Doc>{}, false);
      }
    }
  }

  final _subs = <StreamSubscription<Object?>>[];

  /// Changes made on another device show up here live.
  void _startSync(String uid) {
    for (final c in [...collections, 'meta']) {
      _subs.add(_user.collection(c).snapshots().listen((s) {
        if (_uid != uid || (s.metadata.isFromCache && s.docs.isEmpty)) return;
        final docs = {for (final d in s.docs) d.id: d.data()};
        if (c == 'meta') {
          _settings = {..._defaults, ...?docs['settings']};
        } else {
          _data[c] = docs;
        }
        notifyListeners();
      }, onError: (Object e) => debugPrint('Sync $c: $e')));
    }
  }

  Future<void> _stopSync() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  /// Firestore queues writes while offline, so the screen never waits for the network.
  void _push(Future<void> write) => unawaited(write.catchError((Object e) => debugPrint('Cloud save failed: $e')));

  Future<void> deleteCloudData() async {
    await _stopSync();
    for (final c in [...collections, 'meta']) {
      final snap = await _user.collection(c).get(const GetOptions(source: Source.server));
      for (var i = 0; i < snap.docs.length; i += 400) {
        final batch = _fs!.batch();
        for (final d in snap.docs.skip(i).take(400)) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
  }

  /// Everything the user has stored, as readable JSON.
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
        'app': 'ReelCast', 'version': 1, 'exported': DateTime.now().toIso8601String(),
        'settings': _settings, for (final c in collections) c: _data[c]!.values.toList(),
      });

  /// Adds items from [exportJson]. Returns how many were restored; throws [FormatException] on bad input.
  Future<int> importJson(String text) async {
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'ReelCast') throw const FormatException('Not a ReelCast backup');
    var n = 0;
    for (final c in collections) {
      for (final d in (j[c] as List?) ?? const []) {
        if (d is! Map || d['id'] is! String) continue;
        await put(c, Doc.from(d), silent: true);
        n++;
      }
    }
    notifyListeners();
    return n;
  }

  List<Doc> _readLocal(String c) {
    final raw = _prefs?.getString('data:$c');
    return raw == null ? [] : (jsonDecode(raw) as List).map((e) => Doc.from(e as Map)).toList();
  }

  Future<void> _writeLocal(String c) => _prefs!.setString('data:$c', jsonEncode(_data[c]!.values.toList()));

  Future<Doc> put(String col, Doc doc, {bool silent = false}) async {
    final d = {...doc, 'id': doc['id'] ?? newId(), 'updatedAt': DateTime.now().millisecondsSinceEpoch};
    _data[col]![d['id'] as String] = d;
    if (!silent) notifyListeners();
    if (isCloud) {
      _push(_user.collection(col).doc(d['id'] as String).set(d));
    } else {
      await _writeLocal(col);
    }
    return d;
  }

  Future<void> remove(String col, String id) async {
    _data[col]!.remove(id);
    notifyListeners();
    if (isCloud) {
      _push(_user.collection(col).doc(id).delete());
    } else {
      await _writeLocal(col);
    }
  }

  Future<void> saveSettings(Doc patch) async {
    _settings = {..._settings, ...patch};
    notifyListeners();
    if (isCloud) {
      _push(_user.collection('meta').doc('settings').set(patch, SetOptions(merge: true)));
    } else {
      await _prefs!.setString('settings', jsonEncode(_settings));
    }
  }

  void touch() => notifyListeners();

  static const defaultChecklist = [
    ['Rod & reel (spooled)', 'Tackle'], ['Spare line / leader', 'Tackle'], ['Hooks (assorted sizes)', 'Tackle'], ['Sinkers', 'Tackle'],
    ['Swivels & clips', 'Tackle'], ['Lures / soft plastics', 'Tackle'], ['Bait (fresh or frozen)', 'Bait'], ['Bait knife & board', 'Bait'],
    ['Cooler box & ice', 'Bait'], ['Pliers / hook remover', 'Tools'], ['Line clippers', 'Tools'], ['Measuring tape / brag mat', 'Tools'],
    ['Landing net or gaff', 'Tools'], ['Rod holder / sand spike', 'Tools'], ['Recreational fishing permit', 'Legal'], ['ID', 'Legal'],
    ['Head torch + spare batteries', 'Safety'], ['Sunscreen SPF50 & hat', 'Safety'], ['Polarised sunglasses', 'Safety'],
    ['Non-slip shoes (rocks)', 'Safety'], ['First-aid kit', 'Safety'], ['Rain jacket / warm layer', 'Comfort'], ['Water & snacks', 'Comfort'],
    ['Chair', 'Comfort'], ['Towel & rag', 'Comfort'], ['Phone charged / power bank', 'Comfort'], ['Rubbish bag', 'Comfort'],
  ];

  Future<void> _seedChecklist() async {
    if (_data['checklist']!.isNotEmpty || _settings['checklistSeeded'] == true) return;
    for (var i = 0; i < defaultChecklist.length; i++) {
      await put('checklist', {'id': 'cl$i', 'label': defaultChecklist[i][0], 'group': defaultChecklist[i][1], 'checked': false}, silent: true);
    }
    await saveSettings({'checklistSeeded': true});
  }
}
