import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelcast/services/auth.dart';
import 'package:reelcast/services/store.dart';
import 'package:reelcast/ui/map_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('password and email checks', () {
    expect(AuthService.passwordProblem('short1'), isNotNull);
    expect(AuthService.passwordProblem('onlyletters'), isNotNull);
    expect(AuthService.passwordProblem('kabeljou7'), isNull);
    expect(AuthService.looksLikeEmail(' a@b.co '), isTrue);
    expect(AuthService.looksLikeEmail('a@b'), isFalse);
  });

  test('without Firebase settings the app starts in guest mode', () async {
    SharedPreferences.setMockInitialValues({});
    await AuthService.instance.init();
    expect(AuthService.instance.available, isFalse);
    expect(Store.instance.isCloud, isFalse);
  });

  test('backup restores into an empty app and rejects other text', () async {
    final store = Store.instance;
    SharedPreferences.setMockInitialValues({});
    await store.useLocal();
    await store.put('gear', {'id': 'rod', 'name': '9 ft rod', 'type': 'Rod'});
    final backup = store.exportJson();
    await store.remove('gear', 'rod');
    expect(store.get('gear', 'rod'), isNull);
    expect(await store.importJson(backup), greaterThan(0));
    expect(store.get('gear', 'rod')!['name'], '9 ft rod');
    expect(() => store.importJson('{}'), throwsFormatException);
    expect(() => store.importJson('hello'), throwsFormatException);
    expect((jsonDecode(backup) as Map)['app'], 'ReelCast');
  });

  test('auto map style follows the theme', () {
    expect(resolveMapStyle('auto', Brightness.dark).id, 'dark');
    expect(resolveMapStyle('auto', Brightness.light).id, 'coast');
    expect(resolveMapStyle('satellite', Brightness.dark).id, 'satellite');
  });
}
