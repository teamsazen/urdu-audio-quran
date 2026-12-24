import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../core/cloud/analytics.dart';
import 'local_notifications.dart';

/// Firebase messages sent from the console or the server.
///
/// A message may carry data `surah: <1–114>`; tapping it then opens that
/// surah and plays it. With data `update: 1` tapping it checks the store
/// for a newer version right away (see app_updater.dart). Without either the
/// app just opens.
///
/// * App closed or in the background: the system shows the message (icon,
///   colour and channel come from AndroidManifest.xml).
/// * App open: Android doesn't show it, so it is shown here as a local
///   notification; iOS shows it through the presentation options below.
final push = Push._();

class Push {
  Push._();

  bool _started = false;

  /// Call once Firebase is up.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final m = FirebaseMessaging.instance;
      await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen(_onForeground, onError: (_) {});
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpened, onError: (_) {});
      final initial = await m.getInitialMessage();
      if (initial != null) _onOpened(initial);
    } on Object catch (e) {
      if (kDebugMode) debugPrint('[push] could not start: $e');
    }
  }

  static int? _surahOf(RemoteMessage m) {
    final n = int.tryParse('${m.data['surah'] ?? ''}');
    return n != null && n >= 1 && n <= 114 ? n : null;
  }

  static bool _updateOf(RemoteMessage m) {
    final v = '${m.data['update'] ?? ''}'.trim().toLowerCase();
    return v == '1' || v == 'true';
  }

  void _onForeground(RemoteMessage m) {
    analytics.pushReceived(foreground: true);
    final n = m.notification;
    if (n == null || !Platform.isAndroid) return;
    unawaited(
      localNotifications.showNow(
        id: (m.messageId ?? '${DateTime.now().millisecondsSinceEpoch}').hashCode & 0x7fffffff,
        title: n.title,
        body: n.body,
        payload: 'push:${_surahOf(m) ?? ''}${_updateOf(m) ? ':update' : ''}',
      ),
    );
  }

  void _onOpened(RemoteMessage m) {
    final surah = _surahOf(m);
    final update = _updateOf(m);
    analytics.pushOpen(surah, update: update);
    if (surah != null) surahToOpen.value = surah;
    if (update) updateRequested.value = true;
  }
}
