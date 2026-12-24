import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:urdu_audio_quran/features/insights/insights_store.dart';

void main() {
  final today = DateTime(2026, 11, 18, 21);
  String k(int daysAgo) => ListeningStats.keyOf(today.subtract(Duration(days: daysAgo)));

  ListeningStats stats(Map<int, int> daysAgoToSecs) {
    final s = ListeningStats.empty();
    for (final e in daysAgoToSecs.entries) {
      s.daily[k(e.key)] = e.value;
    }
    return s;
  }

  test('streaks', () {
    final s = stats({0: 100, 1: 100, 2: 100, 4: 100, 5: 100, 6: 100, 7: 100, 9: 10});
    expect(s.currentStreak(now: today), 3);
    expect(s.longestStreak, 4);
    // Today not started yet: the streak still counts up to yesterday.
    expect(stats({1: 60, 2: 60}).currentStreak(now: today), 2);
    expect(stats({2: 60}).currentStreak(now: today), 0);
  });

  test('weeks and days', () {
    final s = stats({0: 60, 6: 30, 7: 600, 13: 5});
    expect(s.weekTotal(now: today), 90);
    expect(s.weekTotal(weeksAgo: 1, now: today), 605);
    final days = s.lastDays(7, now: today);
    expect(days.length, 7);
    expect(days.last.$2, 60);
    expect(days.first.$2, 30);
  });

  test('round-trips through JSON', () {
    final s = stats({0: 120})
      ..perSurah[67] = 120
      ..completed[67] = 1
      ..hours[21] = 120;
    final back = ListeningStats.fromJson(s.toJson().map((k, v) => MapEntry(k, v)));
    expect(back.totalSeconds, 120);
    expect(back.top(1).single, (67, 120));
    expect(back.surahsCompleted, 1);
    expect(back.partsOfDay[3], 120);
  });

  test('store-screenshot sample data looks real', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await seedSampleInsights(prefs, now: today);
    final st = ListeningStats.fromJson(jsonDecode(prefs.getString('insights.v1')!) as Map<String, dynamic>);
    expect(st.currentStreak(now: today), 12);
    expect(st.perSurah.values.every((v) => v >= 0), isTrue, reason: 'no negative times');
    expect(st.perSurah.values.fold(0, (a, b) => a + b), st.totalSeconds);
    expect(st.top(5).map((e) => e.$1), [36, 67, 55, 18, 56]);
    expect(st.surahsHeard, greaterThan(30));
    expect(st.partsOfDay.indexOf(st.partsOfDay.reduce((a, b) => a > b ? a : b)), 3, reason: 'night is the favourite');
    // ignore: avoid_print
    print('streak ${st.currentStreak(now: today)} longest ${st.longestStreak} total ${st.totalSeconds ~/ 60} min, heard ${st.surahsHeard}, done ${st.surahsCompleted}, week ${st.weekTotal(now: today) ~/ 60} vs ${st.weekTotal(weeksAgo: 1, now: today) ~/ 60} min');
  });
}
