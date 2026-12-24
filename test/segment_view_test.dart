import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/core/theme/app_theme.dart';
import 'package:urdu_audio_quran/data/models.dart';
import 'package:urdu_audio_quran/features/reader/segment_view.dart';

void main() {
  setUpAll(() async {
    // The real Nastaleeq face: with the test font every line wraps to full width
    // and the bug can't show.
    final loader = FontLoader(urduFont)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/JameelNooriNastaleeq.ttf').readAsBytesSync())));
    await loader.load();
  });

  // A short, one-line segment: the case where the highlight used to drift.
  final words = [const Word('شروع', 0, 0.5), const Word('اللہ', 0.5, 1), const Word('کے', 1, 1.3), const Word('نام', 1.3, 1.8)];
  final segment = Segment(0, 0, 1.8, words, 0);

  testWidgets('highlight layer sits exactly on the text, short lines included', (tester) async {
    final active = ValueNotifier<int>(0);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: SizedBox(
          width: 400,
          child: SegmentView(segment: segment, activeWord: active, tracking: true, fontSize: 26, onWordTap: (_) {}),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final paras = tester
        .renderObjectList<RenderParagraph>(find.byType(RichText))
        .where((p) => p.text.toPlainText() == 'شروع اللہ کے نام')
        .toList();
    expect(paras, hasLength(2), reason: 'text layer and highlight layer');
    final a = paras[0], b = paras[1];
    expect(a.size, b.size);
    expect(a.localToGlobal(Offset.zero), b.localToGlobal(Offset.zero));
    // Same word, same box in both layers.
    const first = TextSelection(baseOffset: 0, extentOffset: 4);
    expect(a.getBoxesForSelection(first).first.toRect(), b.getBoxesForSelection(first).first.toRect());
  });
}
