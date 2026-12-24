import 'dart:math' as math;

import '../../data/models.dart';

/// Forgiving, instant surah search.
///
/// Every surah is indexed under its English name, its other spellings (Yaseen,
/// Tabarak, Bani Israil…), its meaning, its Urdu and Arabic names and its number.
/// A query is folded the same way (case, accents, "al-", doubled letters, common
/// Roman-Urdu spelling swaps like ee→i, q→k, th→s) and then compared in tiers:
/// exact, prefix, consonant skeleton (so "mlk" finds Mulk), substring, typo
/// distance and subsequence. "mul", "mulk", "molk", "mlk", "almulk" and "almolk"
/// all put Al-Mulk first.
class SurahSearchEngine {
  SurahSearchEngine(this.surahs) : _entries = [for (final s in surahs) _Entry.of(s)];

  final List<Surah> surahs;
  final List<_Entry> _entries;

  List<SurahMatch> search(String query) {
    final raw = _asciiDigits(query.trim());
    if (raw.isEmpty) return [for (final s in surahs) SurahMatch(s, 0, null)];

    final number = int.tryParse(raw);
    if (number != null) return _byNumber(raw, number);

    // "286 ayahs", "7 ayat", "ayat 30", "30 آیات": by number of ayahs only.
    final ayahQuery = _ayahCount.firstMatch(raw) ?? _ayahCountAfter.firstMatch(raw);
    if (ayahQuery != null) return _byAyahCount(int.parse(ayahQuery.group(1)!));

    final matches = <SurahMatch>[];
    if (hasArabicScript(raw)) {
      final q = normalizeArabic(raw, stripArticle: false);
      final qs = normalizeArabic(raw, stripArticle: true);
      for (final e in _entries) {
        var best = 0;
        for (final k in e.arabicKeys) {
          best = math.max(best, _scoreText(q, k));
          if (qs.isNotEmpty) best = math.max(best, _scoreText(qs, k));
        }
        if (best > 0) matches.add(SurahMatch(e.surah, best, null));
      }
    } else {
      final variants = latinQueryVariants(raw);
      if (variants.isEmpty) return const [];
      // Meanings are plain English, so match them on the words as typed, not folded.
      final words = [
        for (final w in raw.toLowerCase().split(RegExp(r'[^a-z]+')))
          if (w.length >= 3 && w != 'the') w,
      ];
      for (final e in _entries) {
        var best = 0;
        String? via;
        for (final key in e.latinKeys) {
          for (final q in variants) {
            final sc = _scoreLatin(q, key);
            if (sc > best) {
              best = sc;
              via = key.label;
            }
          }
        }
        for (final w in e.meaningWords) {
          for (final q in words) {
            if (w.startsWith(q)) {
              final sc = 560 - (w.length - q.length);
              if (sc > best) {
                best = sc;
                via = e.surah.meaning;
              }
            }
          }
        }
        if (best > 0) {
          // Only mention the alias when it isn't simply the surah's own name.
          final showVia = via != null && via != e.surah.english;
          matches.add(SurahMatch(e.surah, best, showVia ? via : null));
        }
      }
    }
    matches.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : a.surah.number.compareTo(b.surah.number);
    });
    // Once something matches well, hide the long tail of loose guesses.
    if (matches.isEmpty) return matches;
    final top = matches.first.score;
    final tier = top >= 840 ? 600 : (top >= 700 ? 500 : 300);
    final cutoff = top - 150 > tier ? top - 150 : tier;
    return matches.where((m) => m.score >= cutoff).toList();
  }

  static final _ayahCount = RegExp(r'^(\d+)\s*(ayahs?|ayats?|ayaat|aayat|ayaats?|verses?|آیات|آیت|ایات|آیتیں)$', caseSensitive: false);
  static final _ayahCountAfter = RegExp(r'^(?:ayahs?|ayats?|ayaat|aayat|verses?|آیات|آیت)\s*(\d+)$', caseSensitive: false);

  /// Urdu/Persian and Arabic-Indic digits typed on an Urdu keyboard count as numbers.
  static String _asciiDigits(String s) => s.replaceAllMapped(RegExp('[\u0660-\u0669\u06F0-\u06F9]'), (m) {
    final c = m[0]!.codeUnitAt(0);
    return String.fromCharCode(0x30 + (c >= 0x06F0 ? c - 0x06F0 : c - 0x0660));
  });

  List<SurahMatch> _byAyahCount(int n) => [
    for (final s in surahs)
      if (s.ayahs == n) SurahMatch(s, 850, '$n ayahs'),
  ];

  List<SurahMatch> _byNumber(String raw, int n) {
    final out = <SurahMatch>[];
    for (final s in surahs) {
      final str = s.number.toString();
      if (s.ayahs == n) {
        // A bare number can also be a total ayah count ("286" → Al-Baqara).
        out.add(SurahMatch(s, s.number == n ? 1000 : 850, s.number == n ? null : '$n ayahs'));
      } else if (s.number == n) {
        out.add(SurahMatch(s, 1000, null));
      } else if (str.startsWith(raw)) {
        out.add(SurahMatch(s, 700 - str.length, null));
      }
    }
    out.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : a.surah.number.compareTo(b.surah.number);
    });
    return out;
  }

  static int _scoreLatin(String q, _LatinKey k) {
    final key = k.folded;
    if (key == q) return 1000;
    if (key.startsWith(q)) return 900 - math.min(80, key.length - q.length);
    final qs = consonantSkeleton(q);
    if (qs.length >= 2) {
      // Same consonants: prefer the name closest in length ("mlk" → Mulk, not Malaika).
      if (k.skeleton == qs) return 860 - math.min(120, 30 * (key.length - q.length).abs());
      if (k.skeleton.startsWith(qs)) return 760 - math.min(60, k.skeleton.length - qs.length);
    }
    if (q.length >= 3 && key.contains(q)) return 580;
    if (q.length >= 4) {
      final allowed = q.length >= 7 ? 2 : 1;
      final prefix = key.length > q.length ? key.substring(0, q.length) : key;
      final d = math.min(damerau(q, key), damerau(q, prefix));
      if (d <= allowed) return 620 - 60 * d;
    }
    if (qs.length >= 3 && damerau(qs, k.skeleton) <= 1) return 520;
    if (q.length >= 3 && isSubsequence(q, key)) return 360 - math.min(100, key.length - q.length);
    return 0;
  }

  static int _scoreText(String q, String key) {
    if (q.isEmpty || key.isEmpty) return 0;
    if (key == q) return 1000;
    if (key.startsWith(q)) return 900 - math.min(80, key.length - q.length);
    if (key.contains(q)) return 650;
    if (q.length >= 3 && damerau(q, key) <= 1) return 560;
    return 0;
  }
}

class SurahMatch {
  const SurahMatch(this.surah, this.score, this.matchedVia);

  final Surah surah;
  final int score;

  /// The alias or meaning that matched, when it differs from the English name.
  final String? matchedVia;
}

class _LatinKey {
  _LatinKey(this.label, this.folded) : skeleton = consonantSkeleton(folded);
  final String label;
  final String folded;
  final String skeleton;
}

class _Entry {
  _Entry(this.surah, this.latinKeys, this.arabicKeys, this.meaningWords);

  factory _Entry.of(Surah s) {
    final keys = <String, _LatinKey>{};
    void add(String label) {
      for (final f in {foldLatin(label), foldLatin(stripLatinArticle(label))}) {
        if (f.isNotEmpty) keys.putIfAbsent(f, () => _LatinKey(label, f));
      }
    }

    add(s.english);
    s.aliases.forEach(add);
    final arabic = {
      normalizeArabic(s.urdu, stripArticle: false),
      normalizeArabic(s.urdu, stripArticle: true),
      normalizeArabic(s.arabic, stripArticle: false),
      normalizeArabic(s.arabic, stripArticle: true),
    }..remove('');
    final meaning = [
      for (final w in s.meaning.toLowerCase().split(RegExp(r'[^a-z]+')))
        if (w.length >= 3 && w != 'the') w,
    ];
    return _Entry(s, keys.values.toList(), arabic.toList(), meaning);
  }

  final Surah surah;
  final List<_LatinKey> latinKeys;
  final List<String> arabicKeys;
  final List<String> meaningWords;
}

// ---------------------------------------------------------------------------
// Normalisation helpers (public so they can be unit-tested).

final _arabicScript = RegExp(r'[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]');
final _harakat = RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]');
final _nonLetters = RegExp(r'[^؀-ۿݐ-ݿ]');

bool hasArabicScript(String s) => _arabicScript.hasMatch(s);

/// Folds Arabic and Urdu spellings together: no diacritics, one form of each letter.
String normalizeArabic(String s, {required bool stripArticle}) {
  var t = s.replaceAll(_harakat, '');
  const map = {
    'ي': 'ی',
    'ى': 'ی',
    'ئ': 'ی',
    'ے': 'ی',
    'ك': 'ک',
    'ة': 'ہ',
    'ه': 'ہ',
    'ھ': 'ہ',
    'ۃ': 'ہ',
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ؤ': 'و',
    'ۡ': '',
  };
  final b = StringBuffer();
  for (final ch in t.split('')) {
    b.write(map[ch] ?? ch);
  }
  t = b.toString();
  t = t.replaceFirst(RegExp(r'^\s*سور[ہت]\s*'), '');
  t = t.replaceAll(_nonLetters, '');
  if (stripArticle && t.startsWith('ال') && t.length > 3) t = t.substring(2);
  return t;
}

const _articles = ['al', 'el', 'ul', 'an', 'ar', 'as', 'ash', 'at', 'az', 'ad', 'adh', 'ath', 'aal'];
final _surahWord = RegExp(r'^(surah|surat|sura|soorah|surah-|suraa)\b[\s\-]*');

/// "Al-Mulk" → "Mulk", "Ash-Shams" → "Shams". Leaves names without a hyphenated
/// article alone, so "Anfal" isn't mangled.
String stripLatinArticle(String s) {
  final m = RegExp(r'^([A-Za-z]{2,3})[-\s]+(.+)$').firstMatch(s.trim());
  if (m != null && _articles.contains(m.group(1)!.toLowerCase())) return m.group(2)!;
  return s;
}

/// The forms of a typed query worth trying: as typed, and with a leading article removed.
List<String> latinQueryVariants(String raw) {
  var q = raw.toLowerCase().trim().replaceFirst(_surahWord, '');
  final out = <String>{};
  final full = foldLatin(q);
  if (full.isNotEmpty) out.add(full);
  final stripped = foldLatin(stripLatinArticle(q));
  if (stripped.isNotEmpty) out.add(stripped);
  // "almulk" typed without a hyphen: also try without each article prefix.
  final letters = q.replaceAll(RegExp(r'[^a-z]'), '');
  for (final a in _articles) {
    if (letters.startsWith(a) && letters.length - a.length >= 3) {
      out.add(foldLatin(letters.substring(a.length)));
    }
  }
  return out.toList();
}

/// Lower-case letters only, with Roman-Urdu spelling variations collapsed.
String foldLatin(String s) {
  var t = s.toLowerCase();
  const accents = {
    'á': 'a',
    'â': 'a',
    'ā': 'a',
    'ī': 'i',
    'í': 'i',
    'ū': 'u',
    'ú': 'u',
    'é': 'e',
    'ḥ': 'h',
    'ṣ': 's',
    'ṭ': 't',
    'ẓ': 'z',
    'ḍ': 'd',
  };
  t = t.split('').map((c) => accents[c] ?? c).join();
  t = t.replaceAll(RegExp(r'[^a-z]'), '');
  if (t.isEmpty) return t;
  const swaps = [
    ['ee', 'i'],
    ['ii', 'i'],
    ['oo', 'u'],
    ['ou', 'u'],
    ['uu', 'u'],
    ['aa', 'a'],
    ['ph', 'f'],
    ['kh', 'k'],
    ['q', 'k'],
    ['ck', 'k'],
    ['dh', 'z'],
    ['th', 's'],
    ['w', 'u'],
    ['y', 'i'],
    ['e', 'a'],
    ['o', 'u'],
  ];
  for (final s in swaps) {
    t = t.replaceAll(s[0], s[1]);
  }
  // Collapse doubled letters (Muzzammil → muzamil) and drop a silent final h.
  t = t.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m.group(1)!);
  if (t.length > 3 && t.endsWith('h')) t = t.substring(0, t.length - 1);
  return t;
}

/// First letter plus the remaining consonants: "mulk" → "mlk", "almulk" → "almlk".
String consonantSkeleton(String folded) {
  if (folded.length <= 1) return folded;
  final rest = folded.substring(1).replaceAll(RegExp(r'[aiu]'), '');
  return (folded[0] + rest).replaceAllMapped(RegExp(r'(.)\1+'), (m) => m.group(1)!);
}

/// Optimal string alignment distance (Levenshtein plus adjacent swaps).
int damerau(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final d = List.generate(a.length + 1, (_) => List<int>.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = math.min(math.min(d[i - 1][j] + 1, d[i][j - 1] + 1), d[i - 1][j - 1] + cost);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        v = math.min(v, d[i - 2][j - 2] + 1);
      }
      d[i][j] = v;
    }
  }
  return d[a.length][b.length];
}

bool isSubsequence(String needle, String hay) {
  var i = 0;
  for (var j = 0; j < hay.length && i < needle.length; j++) {
    if (needle[i] == hay[j]) i++;
  }
  return i == needle.length;
}

// ---------------------------------------------------------------------------
// Full-text search over the Urdu translation.

/// Normalises Urdu text for substring search (keeps word spaces).
String normalizeUrduText(String s) {
  var t = s.replaceAll(_harakat, '');
  const map = {'ي': 'ی', 'ى': 'ی', 'ئ': 'ی', 'ك': 'ک', 'ة': 'ہ', 'ه': 'ہ', 'ۃ': 'ہ', 'أ': 'ا', 'إ': 'ا', 'ٱ': 'ا'};
  final b = StringBuffer();
  for (final ch in t.split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'[^؀-ۿݐ-ݿ\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Lines of the translation that contain every word of [query], best first.
List<IndexedLine> searchTranslation(List<IndexedLine> index, String query, {int limit = 60}) {
  final terms = normalizeUrduText(query).split(' ').where((w) => w.isNotEmpty).toList();
  if (terms.isEmpty || terms.join().length < 2) return const [];
  final phrase = terms.join(' ');
  final exact = <IndexedLine>[], loose = <IndexedLine>[];
  for (final line in index) {
    if (line.normalized.contains(phrase)) {
      exact.add(line);
    } else if (terms.length > 1 && terms.every(line.normalized.contains)) {
      loose.add(line);
    }
    if (exact.length >= limit) break;
  }
  return [...exact, ...loose].take(limit).toList();
}
