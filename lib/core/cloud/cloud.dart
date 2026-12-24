import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../features/insights/insights_store.dart';
import '../../firebase_options.dart';
import '../settings.dart';
import 'analytics.dart';

/// Everything online, all of it optional.
///
/// It starts after the first frame and runs entirely in the background: no
/// screen ever waits for it. Offline, or if Firebase can't start, the app
/// works exactly as before; each step simply tries again on the next launch.
///
/// On start: Firebase and App Check, an anonymous sign-in (kept across
/// launches), then `users/{uid}` with the FCM token, and, if Online sync is
/// on, the day's backup of the listening insights.
final cloudProvider = Provider<Cloud>((ref) => Cloud(ref));

class Cloud {
  Cloud(this._ref);

  final Ref _ref;
  final _firebase = Completer<bool>();
  final _user = Completer<User?>();
  bool _started = false;

  /// Builds that aren't installed from the store can't pass Play Integrity /
  /// App Attest; `--dart-define=APP_CHECK_DEBUG=true` uses the debug provider
  /// (its token is printed in the device log, to allow it in the console).
  static const _appCheckDebug = kDebugMode || bool.fromEnvironment('APP_CHECK_DEBUG');

  /// Completes with whether Firebase started.
  Future<bool> get ready => _firebase.future;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      await FirebaseAppCheck.instance.activate(
        providerAndroid: _appCheckDebug ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
        providerApple: _appCheckDebug ? const AppleDebugProvider() : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      analytics.attach(FirebaseAnalytics.instance);
      _firebase.complete(true);
    } on Object catch (e) {
      _log('Firebase did not start: $e');
      if (!_firebase.isCompleted) _firebase.complete(false);
      if (!_user.isCompleted) _user.complete(null);
      return;
    }
    unawaited(_signIn());
  }

  // ── Anonymous user ─────────────────────────────────────────────────────────

  Future<void> _signIn() async {
    final auth = FirebaseAuth.instance;
    // Offline the first sign-in fails; try a few more times while the app is open.
    for (final wait in const [Duration.zero, Duration(seconds: 30), Duration(minutes: 2), Duration(minutes: 10)]) {
      await Future<void>.delayed(wait);
      try {
        final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
        if (user == null) continue;
        analytics.userId(user.uid);
        _user.complete(user);
        unawaited(_registerDevice(user.uid));
        unawaited(syncInsights(trigger: 'startup'));
        return;
      } on Object catch (e) {
        _log('Anonymous sign-in failed: $e');
      }
    }
    if (!_user.isCompleted) _user.complete(null);
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) => FirebaseFirestore.instance.collection('users').doc(uid);

  /// `users/{uid}`: id, fcm (the messaging token), createdAt, updatedAt, and,
  /// written once when the document is created, the install it came from:
  /// appVersion, buildNumber, platform (android / ios) and osVersion.
  /// Written only when the token changes, so a launch normally costs nothing.
  Future<void> _registerDevice(String uid) async {
    final token = await _fcmToken();
    await _saveUser(uid, token);
    // The classic FCM token, not the newer installation-ID registration: it is
    // what the console, the Admin SDK and the HTTP v1 API send to today.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen((t) => _saveUser(uid, t), onError: (_) {});
  }

  Future<String?> _fcmToken() async {
    final m = FirebaseMessaging.instance;
    try {
      if (Platform.isIOS) {
        // The FCM token needs the APNs one, which can take a moment after launch.
        for (var i = 0; i < 10 && await m.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (await m.getAPNSToken() == null) return null;
      }
      // ignore: deprecated_member_use
      return await m.getToken();
    } on Object catch (e) {
      _log('No FCM token: $e');
      return null;
    }
  }

  Future<void> _saveUser(String uid, String? token) async {
    final prefs = _ref.read(prefsProvider);
    final createdKey = 'cloud.created.$uid';
    final savedKey = 'cloud.token.$uid';
    if ((prefs.getBool(createdKey) ?? false) && prefs.getString(savedKey) == (token ?? '')) return;
    final doc = _userDoc(uid);
    final now = FieldValue.serverTimestamp();
    try {
      if (prefs.getBool(createdKey) ?? false) {
        await doc.update({'fcm': token, 'updatedAt': now});
      } else {
        try {
          await doc.set({'id': uid, 'fcm': token, 'createdAt': now, 'updatedAt': now, ...await _installInfo()});
        } on FirebaseException catch (e) {
          // Already there (e.g. app data cleared but the sign-in survived): the
          // rules let an existing user change only the token.
          if (e.code != 'permission-denied') rethrow;
          await doc.update({'fcm': token, 'updatedAt': now});
        }
        await prefs.setBool(createdKey, true);
      }
      await prefs.setString(savedKey, token ?? '');
    } on Object catch (e) {
      _log('Saving the user failed: $e');
    }
  }

  /// Where this install started: app version and build, platform and OS
  /// version ("15" on Android, "18.1" on iOS). Unknown parts are left out.
  static Future<Map<String, String>> _installInfo() async {
    final out = <String, String>{'platform': Platform.isIOS ? 'ios' : (Platform.isAndroid ? 'android' : Platform.operatingSystem)};
    try {
      final app = await PackageInfo.fromPlatform();
      out['appVersion'] = app.version;
      out['buildNumber'] = app.buildNumber;
    } on Object {
      // Leave the app fields out.
    }
    try {
      final device = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        out['osVersion'] = (await device.androidInfo).version.release;
      } else if (Platform.isIOS) {
        out['osVersion'] = (await device.iosInfo).systemVersion;
      }
    } on Object {
      // Leave the OS version out.
    }
    return out;
  }

  // ── Insights backup ────────────────────────────────────────────────────────

  /// Backs up the insights to `users/{uid}/insights/stats`, if Online sync is
  /// on. At launch only once a day; turning the toggle on syncs at once.
  Future<void> syncInsights({required String trigger}) async {
    final force = trigger != 'startup';
    if (!_ref.read(settingsProvider).onlineSync) return;
    final last = _ref.read(lastSyncedProvider);
    if (!force && last != null && _sameDay(last, DateTime.now())) return;
    if (!await ready) return;
    final user = await _user.future;
    if (user == null || !_ref.read(settingsProvider).onlineSync) return;
    _ref.read(insightsProvider.notifier).flush();
    try {
      await _userDoc(user.uid)
          .collection('insights')
          .doc('stats')
          .set({'stats': _ref.read(insightsProvider).toJson(), 'syncedAt': FieldValue.serverTimestamp()});
      _ref.read(lastSyncedProvider.notifier).set(DateTime.now());
      analytics.insightsSynced(trigger);
    } on Object catch (e) {
      _log('Insights sync failed: $e');
    }
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  /// The system's answer so far, or null while Firebase isn't up.
  Future<AuthorizationStatus?> notificationStatus() async {
    if (!await ready) return null;
    try {
      return (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
    } on Object {
      return null;
    }
  }

  /// Shows the system prompt (once per install the system allows it).
  Future<AuthorizationStatus?> requestNotifications() async {
    if (!await ready.timeout(const Duration(seconds: 5), onTimeout: () => false)) return null;
    try {
      final s = await FirebaseMessaging.instance.requestPermission();
      final user = _user.isCompleted ? await _user.future : null;
      // A fresh grant on iOS can bring the first APNs token; store it.
      if (user != null && s.authorizationStatus == AuthorizationStatus.authorized) unawaited(_registerDevice(user.uid));
      return s.authorizationStatus;
    } on Object catch (e) {
      _log('Notification permission failed: $e');
      return null;
    }
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static void _log(String m) {
    if (kDebugMode) debugPrint('[cloud] $m');
  }
}

/// When the insights were last backed up, on this phone's clock.
final lastSyncedProvider = NotifierProvider<LastSynced, DateTime?>(LastSynced.new);

class LastSynced extends Notifier<DateTime?> {
  static const _key = 'cloud.lastSynced';

  @override
  DateTime? build() {
    final ms = ref.read(prefsProvider).getInt(_key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  void set(DateTime t) {
    state = t;
    ref.read(prefsProvider).setInt(_key, t.millisecondsSinceEpoch);
  }
}

/// "02:34 PM" for today, "02/10" (day/month) for any other day.
String formatLastSynced(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  if (t.year == n.year && t.month == n.month && t.day == n.day) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${two(h)}:${two(t.minute)} ${t.hour < 12 ? 'AM' : 'PM'}';
  }
  return '${two(t.day)}/${two(t.month)}';
}
