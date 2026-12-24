import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/data/models.dart';
import 'package:urdu_audio_quran/features/search/search_engine.dart';

void main() {
  final surahs = [
    for (final j in jsonDecode(File('assets/data/surahs.json').readAsStringSync()) as List)
      Surah.fromJson(j as Map<String, dynamic>),
  ];
  final engine = SurahSearchEngine(surahs);

  int top(String q) {
    final r = engine.search(q);
    return r.isEmpty ? -1 : r.first.surah.number;
  }

  void expectTop(Map<String, int> cases) {
    for (final e in cases.entries) {
      expect(top(e.key), e.value, reason: '"${e.key}" → ${engine.search(e.key).take(3).map((m) => '${m.surah.english}(${m.score})').join(', ')}');
    }
  }

  test('Al-Mulk from every spelling the user listed', () {
    expectTop({
      'mul': 67, 'mulk': 67, 'molk': 67, 'mlk': 67, 'almulk': 67, 'almlk': 67, 'almolk': 67,
      'Al-Mulk': 67, 'al mulk': 67, 'surah mulk': 67, 'Tabarak': 67, 'MULK': 67,
    });
  });

  test('Roman Urdu spellings and typos', () {
    expectTop({
      'yaseen': 36, 'yasin': 36, 'ya sin': 36, 'rehman': 55, 'rahman': 55, 'arrahman': 55,
      'kausar': 108, 'kawthar': 108, 'baqra': 2, 'bakra': 2, 'baqarah': 2, 'fatiha': 1, 'alhamd': 1,
      'bani israil': 17, 'kahaf': 18, 'muzamil': 73, 'muzzammil': 73, 'zariyat': 51, 'dhariyat': 51,
      'ikhlas': 112, 'iklas': 112, 'waqia': 56, 'waqiah': 56, 'jumma': 62, 'nooh': 71, 'takasur': 102,
      'falak': 113, 'naas': 114, 'qadr': 97, 'qadar': 97, 'duha': 93, 'zuha': 93, 'inshirah': 94,
      'tauba': 9, 'taubah': 9, 'momin': 40, 'ham sajda': 41, 'dahr': 76, 'lahab': 111, 'kafiroon': 109,
      'ashshams': 91, 'shams': 91, 'imran': 3, 'maida': 5, 'hujrat': 49, 'yusuf': 12, 'yousaf': 12,
    });
  });

  test('numbers, meanings and Urdu or Arabic script', () {
    expectTop({'67': 67, '1': 1, '114': 114, 'cow': 2, 'opening': 1, 'elephant': 105, 'الملک': 67, 'ملک': 67, 'یس': 36, 'رحمن': 55, 'الرحمٰن': 55, 'فاتحہ': 1, 'سورہ ملک': 67});
  });

  test('a strong match hides loose guesses', () {
    expect(engine.search('almolk').map((m) => m.surah.number), [67]);
    expect(engine.search('mulk').first.surah.number, 67);
    expect(engine.search('yaseen').length, lessThanOrEqualTo(2));
  });

  test('empty query lists all 114 in order', () {
    final r = engine.search('  ');
    expect(r.length, 114);
    expect(r.first.surah.number, 1);
  });

  test('searching inside the Urdu translation', () {
    final index = [
      for (final r in jsonDecode(File('assets/data/search_index.json').readAsStringSync()) as List)
        IndexedLine((r as List)[0] as int, r[1] as int, (r[2] as num).toDouble(), r[3] as String, normalizeUrduText(r[3] as String)),
    ];
    expect(index.length, 9717);
    final rahmat = searchTranslation(index, 'رحمت');
    expect(rahmat, isNotEmpty);
    expect(rahmat.every((l) => l.normalized.contains('رحمت')), isTrue);
    // Several words: every word must appear, in any order.
    final multi = searchTranslation(index, 'جنت باغ');
    expect(multi.every((l) => l.normalized.contains('جنت') && l.normalized.contains('باغ')), isTrue);
    // The opening line of every surah is found.
    expect(searchTranslation(index, 'شروع اللہ کے نام سے', limit: 200).length, greaterThan(100));
    expect(searchTranslation(index, 'ا'), isEmpty); // too short to be useful
  }, skip: File('assets/data/search_index.json').existsSync() ? false : 'the transcripts are not in this repository');

  test('normalisers', () {
    expect(foldLatin('Al-Mulk'), 'almulk');
    expect(consonantSkeleton(foldLatin('mulk')), 'mlk');
    expect(stripLatinArticle('Ash-Shams'), 'Shams');
    expect(stripLatinArticle('Anfal'), 'Anfal');
    expect(damerau('mlku', 'mulk'), 2);
  });

  test('by total number of ayahs', () {
    expectTop({'286 ayahs': 2, '286': 2, 'ayat 200': 3, '۲۸۶': 2, '30 آیات': 32});
    expect(engine.search('7 ayahs').map((m) => m.surah.number), containsAll([1, 107]));
    expect(top('67'), 67);
  });
}
