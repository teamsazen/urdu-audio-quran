import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/cloud/analytics.dart';

/// A surah a notification asked to open; Home picks it up as soon as it can
/// and plays it.
final surahToOpen = ValueNotifier<int?>(null);

/// A notification asked the app to update itself (data `update: 1`); Home
/// picks it up and checks the store right away.
final updateRequested = ValueNotifier<bool>(false);

/// Shows Firebase messages that arrive while the app is open (Android doesn't
/// show those by itself), in the app's "Updates" channel, and routes taps on
/// them. Messages that arrive while the app is closed are shown by the system.
final localNotifications = LocalNotifications._();

class LocalNotifications {
  LocalNotifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _started;

  static const _updates = AndroidNotificationChannel(
    'updates',
    'Updates',
    description: 'Corrections to the text and news about the app',
    importance: Importance.high,
  );

  /// Once per run, in the background.
  Future<bool> start() => _started ??= _start();

  Future<bool> _start() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notification'),
          // The permission is asked by our own flow, never at start-up.
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
        onDidReceiveNotificationResponse: (r) => _open(r.payload),
      );
      // Firebase messages land in this channel (see AndroidManifest.xml).
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_updates);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _open(launch!.notificationResponse?.payload);
      return true;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('[notifications] could not start: $e');
      return false;
    }
  }

  /// `push:<surah>` or `push:<surah>:update` (surah optional).
  void _open(String? payload) {
    final parts = payload?.split(':') ?? const [];
    if (parts.length < 2 || parts.length > 3 || parts[0] != 'push') return;
    final surah = int.tryParse(parts[1]);
    final update = parts.length == 3 && parts[2] == 'update';
    analytics.pushOpen(surah, update: update);
    if (surah != null) surahToOpen.value = surah;
    if (update) updateRequested.value = true;
  }

  Future<void> showNow({required int id, String? title, String? body, required String payload}) async {
    if (!await start()) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _updates.id,
            _updates.name,
            channelDescription: _updates.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_notification',
            color: const Color(0xFF0E6B52), // the app's emerald accent
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } on Object catch (e) {
      if (kDebugMode) debugPrint('[notifications] could not show: $e');
    }
  }
}
