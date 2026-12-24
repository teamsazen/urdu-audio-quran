/// One of the 114 surahs, as described by assets/data/surahs.json.
class Surah {
  const Surah({
    required this.number,
    required this.arabic,
    required this.english,
    required this.meaning,
    required this.urdu,
    required this.revelation,
    required this.ayahs,
    required this.duration,
    required this.aliases,
  });

  factory Surah.fromJson(Map<String, dynamic> j) => Surah(
        number: j['n'] as int,
        arabic: j['ar'] as String,
        english: j['en'] as String,
        meaning: j['tr'] as String,
        urdu: j['ur'] as String,
        revelation: j['type'] as String,
        ayahs: j['ayahs'] as int,
        duration: Duration(milliseconds: ((j['dur'] as num) * 1000).round()),
        aliases: (j['aka'] as List).cast<String>(),
      );

  final int number;
  final String arabic;
  final String english;
  final String meaning;
  final String urdu;

  /// "Meccan" or "Medinan".
  final String revelation;
  final int ayahs;
  final Duration duration;

  /// Other spellings people search for (Yaseen, Tabarak, Bani Israil…).
  final List<String> aliases;

  String get padded => number.toString().padLeft(3, '0');

  /// Text that the Surah Names font renders as this surah's calligraphic name.
  String get glyph => 'surah$padded';

  String get audioAsset => 'audio/$padded.mp3';

  bool get isMeccan => revelation == 'Meccan';
}

class Word {
  const Word(this.text, this.start, this.end);

  final String text;

  /// Seconds from the start of the surah's audio.
  final double start;
  final double end;
}

class Segment {
  const Segment(this.index, this.start, this.end, this.words, this.firstWord);

  /// Position of this segment within its surah, from 0.
  final int index;
  final double start;
  final double end;
  final List<Word> words;

  /// Index of [words].first within [Transcript.words].
  final int firstWord;

  int get lastWord => firstWord + words.length - 1;

  String get text => words.map((w) => w.text).join(' ');
}

class Transcript {
  Transcript(this.surah, this.segments)
      : words = [for (final s in segments) ...s.words],
        _segmentOfWord = [
          for (final s in segments)
            for (var i = 0; i < s.words.length; i++) s.index,
        ];

  factory Transcript.fromJson(Map<String, dynamic> j) {
    final segments = <Segment>[];
    var first = 0;
    for (final (i, raw) in (j['s'] as List).indexed) {
      final s = raw as List;
      final words = [
        for (final w in s[2] as List)
          Word(w[0] as String, (w[1] as num).toDouble(), (w[2] as num).toDouble()),
      ];
      segments.add(Segment(i, (s[0] as num).toDouble(), (s[1] as num).toDouble(), words, first));
      first += words.length;
    }
    return Transcript(j['n'] as int, segments);
  }

  final int surah;
  final List<Segment> segments;
  final List<Word> words;
  final List<int> _segmentOfWord;

  int segmentOfWord(int word) => _segmentOfWord[word];

  /// Index of the word being recited at [seconds]: the last word that has started.
  /// Returns -1 before the first word.
  int wordAt(double seconds) {
    var lo = 0, hi = words.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (words[mid].start <= seconds) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }
}

/// One line of the full-text search index: a segment's Urdu text and where it starts.
class IndexedLine {
  const IndexedLine(this.surah, this.segment, this.start, this.text, this.normalized);

  final int surah;
  final int segment;
  final double start;
  final String text;
  final String normalized;
}
