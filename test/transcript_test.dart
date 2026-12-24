import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/data/models.dart';

import 'support/sample_transcript.dart';

Transcript load(int n) => Transcript.fromJson(
    jsonDecode(File('assets/data/transcripts/${n.toString().padLeft(3, '0')}.json').readAsStringSync()) as Map<String, dynamic>);

void main() {
  final hasContent = File('assets/data/transcripts/114.json').existsSync();

  test('every surah has a transcript with ordered, word-timed segments', () {
    for (var n = 1; n <= 114; n++) {
      final t = load(n);
      expect(t.surah, n);
      expect(t.segments, isNotEmpty, reason: 'surah $n');
      for (var i = 0; i < t.words.length - 1; i++) {
        expect(t.words[i].start, lessThanOrEqualTo(t.words[i + 1].start), reason: 'surah $n word $i out of order');
      }
      for (final s in t.segments) {
        expect(s.end - s.start, lessThanOrEqualTo(12.5), reason: 'surah $n segment ${s.index} too long');
      }
    }
  }, skip: hasContent ? false : 'the transcripts are not in this repository');

  test('wordAt finds the word being recited', () {
    final t = sampleTranscript(1);
    expect(t.wordAt(0), -1); // before the first word
    final w = t.words[5];
    expect(t.wordAt(w.start), 5);
    expect(t.wordAt((w.start + w.end) / 2), 5);
    expect(t.wordAt(1e9), t.words.length - 1);
    expect(t.segmentOfWord(0), 0);
    expect(t.segments.last.lastWord, t.words.length - 1);
  });

  test('046 opens with Ha-Mim, written as in the Quran', () {
    final t = load(46);
    expect(t.segments[1].words.first.text, 'حٰمٓ');
  }, skip: hasContent ? false : 'the transcripts are not in this repository');
}
