import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/core/theme/app_theme.dart';

void main() {
  test('only the muqattaat switch to the Quran face', () {
    expect(isMuqattaat('الٓمّٓ'), isTrue);
    expect(isMuqattaat('حٰمٓ۔'), isTrue);
    expect(isMuqattaat('الٓمّٓصٓ،'), isTrue);
    expect(isMuqattaat('تعالیٰ'), isFalse);
    expect(isMuqattaat('الم'), isFalse);
  });

  test('a line keeps its text and sets only the muqattaat apart', () {
    const base = TextStyle(fontSize: 20, height: 2);
    final span = urduSpan('حٰمٓ عٓسٓقٓ۔ خداے غالب', style: base);
    expect(span.toPlainText(), 'حٰمٓ عٓسٓقٓ۔ خداے غالب');
    final quranic = span.children!.whereType<TextSpan>().where((s) => s.style?.fontFamily == quranFont).map((s) => s.text);
    expect(quranic, ['حٰمٓ', 'عٓسٓقٓ']);
    final q = quranicStyle(base);
    expect(q.fontSize! * q.height!, closeTo(base.fontSize! * base.height!, 1e-9));
  });

  test('plain text stays a single span', () {
    expect(urduSpan('یہ کتاب').children, isNull);
  });
}
