import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/search/search_engine.dart';
import 'models.dart';

final surahsProvider = FutureProvider<List<Surah>>((ref) async {
  final raw = await rootBundle.loadString('assets/data/surahs.json');
  return [for (final j in jsonDecode(raw) as List) Surah.fromJson(j as Map<String, dynamic>)];
});

final searchEngineProvider = Provider<SurahSearchEngine?>((ref) {
  final surahs = ref.watch(surahsProvider).value;
  return surahs == null ? null : SurahSearchEngine(surahs);
});

/// Word-timed transcript of one surah, decoded off the UI thread.
final transcriptProvider = FutureProvider.family<Transcript, int>((ref, number) async {
  final key = 'assets/data/transcripts/${number.toString().padLeft(3, '0')}.json';
  final raw = await rootBundle.loadString(key);
  return compute(_decodeTranscript, raw);
});

Transcript _decodeTranscript(String raw) => Transcript.fromJson(jsonDecode(raw) as Map<String, dynamic>);

/// Every segment of every surah, for searching inside the translation. Loaded the
/// first time someone searches in Urdu script. Empty when the build has no
/// transcripts (see "Audio and text" in the README).
final translationIndexProvider = FutureProvider<List<IndexedLine>>((ref) async {
  final String raw;
  try {
    raw = await rootBundle.loadString('assets/data/search_index.json');
  } on FlutterError {
    return const [];
  }
  return compute(_decodeIndex, raw);
});

List<IndexedLine> _decodeIndex(String raw) => [
      for (final r in jsonDecode(raw) as List)
        IndexedLine(
          (r as List)[0] as int,
          r[1] as int,
          (r[2] as num).toDouble(),
          r[3] as String,
          normalizeUrduText(r[3] as String),
        ),
    ];
