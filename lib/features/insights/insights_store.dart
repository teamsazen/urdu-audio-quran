import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/settings.dart';

/// Raw listening history, kept on this phone only (SharedPreferences).
///
/// Time is wall-clock listening time, counted once a second while audio plays.
@immutable
class ListeningStats {
  const ListeningStats({
    required this.daily,
    required this.perSurah,
    required this.completed,
    required this.hours,
    required this.sessions,
    this.since,
  });

  static ListeningStats empty() => ListeningStats(daily: {}, perSurah: {}, completed: {}, hours: List.filled(24, 0), sessions: 0);

  /// 'yyyy-mm-dd' → seconds listened that day.
  final Map<String, int> daily;

  /// Surah number → seconds listened.
  final Map<int, int> perSurah;

  /// Surah number → times played to the end.
  final Map<int, int> completed;

  /// Hour of day (0–23) → seconds listened.
  final List<int> hours;
  final int sessions;
  final DateTime? since;

  ListeningStats _with({int? sessions, DateTime? since}) => ListeningStats(
        daily: daily,
        perSurah: perSurah,
        completed: completed,
        hours: hours,
        sessions: sessions ?? this.sessions,
        since: since ?? this.since,
      );

  // ── Derived numbers ────────────────────────────────────────────────────────

  /// A day counts towards a streak with at least this much listening.
  static const activeDay = 30;

  int get totalSeconds => daily.values.fold(0, (a, b) => a + b);

  bool get isEmpty => totalSeconds < activeDay;

  static String keyOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int secondsOn(DateTime day) => daily[keyOf(day)] ?? 0;

  /// The last 7 days, oldest first, ending today.
  List<(DateTime, int)> lastDays(int n, {DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    return [for (var i = n - 1; i >= 0; i--) (today.subtract(Duration(days: i)), secondsOn(today.subtract(Duration(days: i))))];
  }

  int weekTotal({int weeksAgo = 0, DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      sum += secondsOn(today.subtract(Duration(days: i + 7 * weeksAgo)));
    }
    return sum;
  }

  /// Consecutive active days ending today (or yesterday, if today hasn't started yet).
  int currentStreak({DateTime? now}) {
    var day = _day(now ?? DateTime.now());
    if (secondsOn(day) < activeDay) day = day.subtract(const Duration(days: 1));
    var n = 0;
    while (secondsOn(day) >= activeDay) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  int get longestStreak {
    final days = daily.entries.where((e) => e.value >= activeDay).map((e) => DateTime.parse(e.key)).toList()..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      run = prev != null && d.difference(prev).inHours.round() == 24 ? run + 1 : 1;
      best = math.max(best, run);
      prev = d;
    }
    return best;
  }

  int get activeDays => daily.values.where((v) => v >= activeDay).length;

  int get averagePerActiveDay => activeDays == 0 ? 0 : totalSeconds ~/ activeDays;

  /// Surahs with at least half a minute of listening.
  int get surahsHeard => perSurah.values.where((v) => v >= activeDay).length;

  int get surahsCompleted => completed.length;

  /// Most listened surahs, longest first.
  List<(int, int)> top(int n) {
    final list = [for (final e in perSurah.entries) if (e.value >= activeDay) (e.key, e.value)]
      ..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
    return list.take(n).toList();
  }

  /// Morning (4–11), afternoon (12–16), evening (17–20), night (21–3).
  List<int> get partsOfDay {
    final out = [0, 0, 0, 0];
    for (var h = 0; h < 24; h++) {
      final i = h >= 4 && h < 12 ? 0 : (h >= 12 && h < 17 ? 1 : (h >= 17 && h < 21 ? 2 : 3));
      out[i] += hours[h];
    }
    return out;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  // ── Storage ────────────────────────────────────────────────────────────────

  Map<String, Object?> toJson() => {
        'd': daily,
        's': perSurah.map((k, v) => MapEntry('$k', v)),
        'c': completed.map((k, v) => MapEntry('$k', v)),
        'h': hours,
        'n': sessions,
        'since': since?.toIso8601String(),
      };

  factory ListeningStats.fromJson(Map<String, dynamic> j) => ListeningStats(
        daily: {for (final e in (j['d'] as Map? ?? {}).entries) e.key as String: (e.value as num).toInt()},
        perSurah: {for (final e in (j['s'] as Map? ?? {}).entries) int.parse(e.key as String): (e.value as num).toInt()},
        completed: {for (final e in (j['c'] as Map? ?? {}).entries) int.parse(e.key as String): (e.value as num).toInt()},
        hours: [for (final v in (j['h'] as List? ?? List.filled(24, 0))) (v as num).toInt()],
        sessions: (j['n'] as num?)?.toInt() ?? 0,
        since: j['since'] == null ? null : DateTime.tryParse(j['since'] as String),
      );
}

final insightsProvider = NotifierProvider<InsightsController, ListeningStats>(InsightsController.new);

class InsightsController extends Notifier<ListeningStats> {
  static const _key = 'insights.v1';
  int _unsaved = 0;
  DateTime? _lastTick;

  @override
  ListeningStats build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return ListeningStats.empty();
    try {
      final s = ListeningStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return s.hours.length == 24 ? s : ListeningStats.empty();
    } on Object {
      return ListeningStats.empty();
    }
  }

  /// One more second of [surah] was heard.
  void tick(int surah, {DateTime? at}) {
    final now = at ?? DateTime.now();
    // A pause of more than half an hour starts a new listening session.
    final newSession = _lastTick == null || now.difference(_lastTick!) > const Duration(minutes: 30);
    _lastTick = now;
    final s = state;
    final k = ListeningStats.keyOf(now);
    s.daily[k] = (s.daily[k] ?? 0) + 1;
    s.perSurah[surah] = (s.perSurah[surah] ?? 0) + 1;
    s.hours[now.hour] += 1;
    state = s._with(sessions: newSession ? s.sessions + 1 : s.sessions, since: s.since ?? now);
    if (++_unsaved >= 15) flush();
  }

  void completed(int surah) {
    state.completed[surah] = (state.completed[surah] ?? 0) + 1;
    state = state._with();
    flush();
  }

  void flush() {
    _unsaved = 0;
    ref.read(prefsProvider).setString(_key, jsonEncode(state.toJson()));
  }

  void reset() {
    _lastTick = null;
    _unsaved = 0;
    ref.read(prefsProvider).remove(_key);
    state = ListeningStats.empty();
  }
}

/// Fills Insights with believable sample listening history, for store
/// screenshots only. Runs only in a build made with
/// `--dart-define=SEED_INSIGHTS=true`; normal builds never call it.
///
/// About five weeks of listening ending today: a current 12-day streak, more
/// at night and after Fajr, with Yaseen, Al-Mulk, Ar-Rahman, Al-Kahf and
/// Al-Waqia on top.
Future<void> seedSampleInsights(SharedPreferences prefs, {DateTime? now}) async {
  final today = DateTime((now ?? DateTime.now()).year, (now ?? DateTime.now()).month, (now ?? DateTime.now()).day);
  final rnd = math.Random(114);
  final s = ListeningStats.empty();

  // Minutes per day, newest first. Day 12 is the gap before the current streak.
  const minutes = [
    18, 26, 14, 31, 22, 9, 27, 35, 16, 24, 12, 29, // current 12-day streak
    0, 21, 33, 17, 25, 11, 0, 28, 19, 23, 0, 15, 30, 13, 20, 0, 26, 18, 14, 22, 0, 16, 24,
  ];
  for (final (i, m) in minutes.indexed) {
    if (m == 0) continue;
    s.daily[ListeningStats.keyOf(today.subtract(Duration(days: i)))] = m * 60 + rnd.nextInt(50);
  }

  // Split the total over surahs: favourites first, then a long tail.
  final total = s.totalSeconds;
  const favourites = {36: 0.16, 67: 0.13, 55: 0.11, 18: 0.10, 56: 0.08, 1: 0.05, 112: 0.03, 78: 0.03};
  var left = total;
  for (final e in favourites.entries) {
    final v = (total * e.value).round();
    s.perSurah[e.key] = v;
    left -= v;
  }
  const tail = [2, 19, 25, 32, 48, 50, 57, 62, 64, 71, 73, 75, 87, 89, 93, 94, 103, 105, 108, 110, 113, 114, 97, 99, 101, 102, 109, 111, 74, 76];
  for (final (i, n) in tail.indexed) {
    final v = i == tail.length - 1 ? left : (left / (tail.length - i) * (0.6 + rnd.nextDouble() * 0.8)).round();
    s.perSurah[n] = (s.perSurah[n] ?? 0) + v;
    left -= v;
  }

  // Heard to the end: most favourites several times, plus some short surahs.
  s.completed.addAll({36: 9, 67: 14, 55: 7, 18: 4, 56: 6, 1: 21, 112: 18, 78: 3, 113: 11, 114: 12, 108: 5, 110: 4, 103: 6, 105: 3, 97: 4, 99: 2, 101: 2, 102: 3, 109: 5, 111: 2, 94: 3});

  // When: mostly night (Al-Mulk before sleep) and after Fajr, some evening.
  const weights = [4, 2, 1, 1, 2, 9, 8, 4, 2, 1, 1, 1, 2, 1, 1, 1, 2, 3, 4, 5, 7, 11, 13, 9];
  final wsum = weights.fold(0, (a, b) => a + b);
  for (var h = 0; h < 24; h++) {
    s.hours[h] = (total * weights[h] / wsum).round();
  }

  final seeded = ListeningStats(
    daily: s.daily,
    perSurah: s.perSurah,
    completed: s.completed,
    hours: s.hours,
    sessions: 61,
    since: today.subtract(Duration(days: minutes.length - 1)),
  );
  await prefs.setString(InsightsController._key, jsonEncode(seeded.toJson()));
}
