import 'package:urdu_audio_quran/data/models.dart';

/// Neutral stand-in text for tests and previews: the real transcripts are not
/// in this repository. Each word lasts half a second, with a short pause
/// between lines.
Transcript sampleTranscript(int surah, {int lines = 24}) {
  const text = 'یہاں اس سورہ کا اردو ترجمہ لفظ بہ لفظ نظر آئے گا۔';
  final words = text.split(' ');
  final segments = <List<Object>>[];
  var t = 0.5;
  for (var i = 0; i < lines; i++) {
    final start = t;
    final timed = <List<Object>>[];
    for (final w in words) {
      timed.add([w, t, t + 0.4]);
      t += 0.5;
    }
    segments.add([start, t - 0.1, timed]);
    t += 0.5;
  }
  return Transcript.fromJson({'n': surah, 's': segments});
}
