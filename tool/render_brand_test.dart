// RETIRED (2026-11-18): the app now uses the book-and-headphones logo from
// design/light_icon_concept/. Running this would overwrite assets/brand/icon.png
// with the old star icon, so the test is skipped. Kept only for reference.
//
// Renders the app icon and splash marks from the same StarPainter the app uses.
//
//   flutter test tool/render_brand_test.dart
//
// Writes PNGs to assets/brand/, then run:
//   dart run flutter_launcher_icons && dart run flutter_native_splash:create
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/core/theme/palette.dart';
import 'package:urdu_audio_quran/widgets/star_mark.dart';

Future<void> _png(String path, int size, void Function(Canvas c, Size s) paint) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  paint(canvas, Size.square(size.toDouble()));
  final img = await rec.endRecording().toImage(size, size);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void _star(Canvas c, Size s, {required double scale, required Color color, Color? fill, required double stroke}) {
  final d = s.width * scale;
  c.save();
  c.translate((s.width - d) / 2, (s.height - d) / 2);
  StarPainter(color: color, fill: fill, strokeWidth: stroke, inner: true).paint(c, Size.square(d));
  c.restore();
}

void main() {
  const emerald = Color(0xFF0E5A4A);
  const emeraldDeep = Color(0xFF083A30);
  const gold = Color(0xFFD8B46C);

  test('render brand assets (retired)', skip: 'Retired: would overwrite the new logo assets.', () async {
    // Full-bleed iOS / legacy icon.
    await _png('assets/brand/icon.png', 1024, (c, s) {
      final rect = Offset.zero & s;
      c.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [emerald, emeraldDeep])
              .createShader(rect),
      );
      _star(c, s, scale: 0.56, color: gold, fill: gold.withValues(alpha: 0.10), stroke: 16);
    });
    // Android adaptive foreground: keep the mark inside the 66% safe zone.
    await _png('assets/brand/icon_foreground.png', 1024, (c, s) {
      _star(c, s, scale: 0.42, color: gold, fill: gold.withValues(alpha: 0.10), stroke: 13);
    });
    // Splash marks, one per theme, sized for Android 12's 288dp icon window.
    await _png('assets/brand/splash_light.png', 576, (c, s) {
      _star(c, s, scale: 0.42, color: Palette.light.brand, fill: Palette.light.brand.withValues(alpha: 0.10), stroke: 8);
    });
    await _png('assets/brand/splash_dark.png', 576, (c, s) {
      _star(c, s, scale: 0.42, color: Palette.dark.brand, fill: Palette.dark.brand.withValues(alpha: 0.10), stroke: 8);
    });
  });
}
