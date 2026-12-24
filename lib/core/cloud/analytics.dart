import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// The app's one analytics entry point.
///
/// Calls never wait and never throw: until Firebase has started in the
/// background they are queued, and if it never starts (no Play Services, a
/// broken install) they are simply dropped. Nothing here can slow the UI.
final analytics = AppAnalytics._();

class AppAnalytics {
  AppAnalytics._();

  FirebaseAnalytics? _fa;
  final _queue = <void Function(FirebaseAnalytics)>[];
  static const _maxQueued = 200;

  /// Firebase is up: send what was queued, then go direct from here on.
  void attach(FirebaseAnalytics fa) {
    _fa = fa;
    unawaited(fa.setAnalyticsCollectionEnabled(!kDebugMode).catchError((_) {}));
    for (final send in _queue) {
      send(fa);
    }
    _queue.clear();
  }

  void _run(void Function(FirebaseAnalytics) send) {
    final fa = _fa;
    if (fa == null) {
      if (_queue.length < _maxQueued) _queue.add(send);
      return;
    }
    send(fa);
  }

  void _event(String name, [Map<String, Object>? params]) => _run((fa) => unawaited(fa.logEvent(name: name, parameters: params).catchError((_) {})));

  void _property(String name, String? value) => _run((fa) => unawaited(fa.setUserProperty(name: name, value: value).catchError((_) {})));

  void userId(String id) => _run((fa) => unawaited(fa.setUserId(id: id).catchError((_) {})));

  // ── Screens ────────────────────────────────────────────────────────────────

  void screen(String name) => _run((fa) => unawaited(fa.logScreenView(screenName: name, screenClass: name).catchError((_) {})));

  // ── Onboarding ─────────────────────────────────────────────────────────────

  void onboardingStart() => _event('onboarding_start');

  void onboardingStep(String step) => _event('onboarding_step', {'step': step});

  void onboardingComplete({required String theme, required bool autoplayNext, required bool notifications}) =>
      _event('onboarding_complete', {'theme': theme, 'autoplay_next': autoplayNext ? 1 : 0, 'notifications': notifications ? 1 : 0});

  // ── Listening ──────────────────────────────────────────────────────────────

  /// [source]: list, moments, continue, search_surah, search_text, mini_player.
  void surahOpen(int surah, String source) => _event('surah_open', {'surah': surah, 'source': source});

  /// A surah starts loading in the player (a new one, not a resume).
  void surahPlay(int surah, {required int fromSecond}) => _event('surah_play', {'surah': surah, 'from_second': fromSecond});

  void playPause(int surah, {required bool playing, required int atSecond}) =>
      _event(playing ? 'playback_resume' : 'playback_pause', {'surah': surah, 'at_second': atSecond});

  void surahComplete(int surah) => _event('surah_complete', {'surah': surah});

  void surahSkip(int surah, {required int to}) => _event('surah_skip', {'surah': surah, 'to': to, 'direction': to > surah ? 'next' : 'previous'});

  void seekJump(int surah, int seconds) => _event('seek_jump', {'surah': surah, 'seconds': seconds});

  void autoplayNext(int from, int to) => _event('autoplay_next', {'surah': from, 'to': to});

  // ── Reading ────────────────────────────────────────────────────────────────

  void wordTap(int surah) => _event('word_tap', {'surah': surah});

  void followResume(int surah) => _event('follow_resume', {'surah': surah});

  void readerSettingsOpen(int surah) => _event('reader_settings_open', {'surah': surah});

  // ── Search ─────────────────────────────────────────────────────────────────

  void searchResultOpen({required String kind, required int surah, required int queryLength}) =>
      _event('search_result_open', {'kind': kind, 'surah': surah, 'query_length': queryLength});

  // ── Settings and preferences ───────────────────────────────────────────────

  void settingChange(String setting, Object value) {
    _event('setting_change', {'setting': setting, 'value': value is bool ? (value ? 1 : 0) : value});
    _property(setting, '$value');
  }

  void notificationPermission({required String source, required String result}) {
    _event('notification_permission', {'source': source, 'result': result});
    _property('notifications', result);
  }

  void onlineSync(bool enabled) {
    _event('online_sync', {'enabled': enabled ? 1 : 0});
    _property('online_sync', enabled ? 'on' : 'off');
  }

    void pushReceived({required bool foreground}) => _event('push_received', {'foreground': foreground ? 1 : 0});

  void pushOpen(int? surah, {bool update = false}) => _event('push_open', {'surah': surah ?? 0, 'update': update ? 1 : 0});

  void insightsSynced(String trigger) => _event('insights_sync', {'trigger': trigger});

  void insightsReset() => _event('insights_reset');

  void reportMistake() => _event('report_mistake');
}
