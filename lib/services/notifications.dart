// Native scheduled notifications: fire even when ReelCast is closed.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'store.dart';

class Notifications {
  Notifications._();
  static final instance = Notifications._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Fishing reminders',
        channelDescription: 'Best fishing days and packing reminders', importance: Importance.high, priority: Priority.high),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (kIsWeb) return; // web build is only a preview
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
      const darwin = DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false);
      await _plugin.initialize(settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ));
      _ready = true;
      Store.instance.addListener(_resync);
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(alert: true, sound: true, badge: true) ??
        await mac?.requestPermissions(alert: true, sound: true, badge: true) ??
        false;
    return ok;
  }

  String _last = '';
  Future<void> _resync() async {
    final upcoming = Store.instance
        .list('reminders')
        .where((r) => (r['at'] as num) > DateTime.now().millisecondsSinceEpoch)
        .toList();
    final sig = upcoming.map((r) => '${r['id']}${r['at']}${r['title']}').join('|');
    if (sig == _last) return;
    _last = sig;
    await _plugin.cancelAll();
    for (final r in upcoming.take(60)) {
      await _plugin.zonedSchedule(
        id: (r['id'] as String).hashCode & 0x7fffffff,
        title: r['title'] as String,
        body: r['type'] == 'pack' ? 'Open your packing checklist' : (r['spotName'] as String?)?.isNotEmpty == true ? r['spotName'] as String : 'Check the forecast',
        scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, (r['at'] as num).toInt()),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
