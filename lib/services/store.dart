// Data layer: Firestore per signed-in user, on-device storage for guests.
// Same API either way, so screens never care which backend is live.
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
    final guest = {for (final c in collections) c: _readLocal(c)};
    _uid = uid;
    _fs = FirebaseFirestore.instance;
    final user = _fs!.collection('users').doc(uid);
    for (final c in collections) {
      final snap = await user.collection(c).get();
      _data[c] = {for (final d in snap.docs) d.id: d.data()};
    }
    final s = await user.collection('meta').doc('settings').get();
    _settings = {..._defaults, ...?s.data()};
    var moved = 0;
    for (final c in collections) {
      for (final d in guest[c]!) {
        if (!_data[c]!.containsKey(d['id'])) {
          await put(c, d, silent: true);
          moved++;
        }
      }
    }
    if (moved > 0) {
      for (final c in collections) {
        await _prefs!.remove('data:$c');
      }
    }
    await _seedChecklist();
    notifyListeners();
    return moved;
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
      await _fs!.collection('users').doc(_uid).collection(col).doc(d['id'] as String).set(d);
    } else {
      await _writeLocal(col);
    }
    return d;
  }

  Future<void> remove(String col, String id) async {
    _data[col]!.remove(id);
    notifyListeners();
    if (isCloud) {
      await _fs!.collection('users').doc(_uid).collection(col).doc(id).delete();
    } else {
      await _writeLocal(col);
    }
  }

  Future<void> saveSettings(Doc patch) async {
    _settings = {..._settings, ...patch};
    notifyListeners();
    if (isCloud) {
      await _fs!.collection('users').doc(_uid).collection('meta').doc('settings').set(_settings);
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
