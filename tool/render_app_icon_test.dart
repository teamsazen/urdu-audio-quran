// Renders the launcher icon files from the logo artwork:
//
//   flutter test tool/render_app_icon_test.dart
//   dart run flutter_launcher_icons
//
// Writes to design/app_icon/ (not bundled in the app):
//   icon.png             1024, opaque: iOS, legacy Android and the Play Store
//   icon_background.png  Android adaptive background: the "mint glow"
//   icon_foreground.png  Android adaptive foreground: the artwork, padded
//   icon_monochrome.png  Android 13+ themed icon: the notification glyph
// and store/play_icon_512.png for the Play Console.
//
// The artwork is assets/brand/icon_foreground.png (the logo on transparent).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = 'design/app_icon';

/// Mint glow: near-white at the centre (a little above it), sage-mint edges.
const _glowCentre = Color(0xFFF3F7F2);
const _glowEdge = Color(0xFFB8D6C4);

/// How much of the icon's width the artwork's bounding box takes. It was
/// about 92%; 80% gives ~6% more room on each side (about 4px on a phone's
/// 60px icon).
const _artworkWidth = 0.80;

Future<ui.Image> _load(String p) async => (await (await ui.instantiateImageCodec(File(p).readAsBytesSync())).getNextFrame()).image;

Future<void> _save(String path, int w, int h, void Function(Canvas c) paint) async {
  final rec = ui.PictureRecorder();
  paint(Canvas(rec));
  final img = await rec.endRecording().toImage(w, h);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
}

/// The visible (non-transparent) bounds of [img].
Future<Rect> _opaqueBounds(ui.Image img) async {
  final px = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  var minX = img.width, minY = img.height, maxX = 0, maxY = 0;
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      if (px[(y * img.width + x) * 4 + 3] > 24) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return Rect.fromLTRB(minX.toDouble(), minY.toDouble(), maxX + 1.0, maxY + 1.0);
}

void _glow(Canvas c, Rect visible, Rect canvas) {
  c.drawRect(
    canvas,
    Paint()..shader = ui.Gradient.radial(visible.center.translate(0, -visible.height * 0.1), visible.width * 0.75, [_glowCentre, _glowEdge]),
  );
}

/// Draws the artwork so its bounding box is [width] wide, centred in [box].
void _artwork(Canvas c, ui.Image art, Rect bounds, Rect box, double width) {
  final scale = box.width * width / bounds.width;
  final dst = Rect.fromCenter(center: box.center, width: bounds.width * scale, height: bounds.height * scale);
  c.drawImageRect(art, bounds, dst, Paint()..filterQuality = FilterQuality.high);
}

/// Notification glyph (a): headphones around an open book, 24×24 grid.
void notificationGlyph(Canvas c, Color color) {
  final fill = Paint()..color = color;
  c.drawPath(
    Path()
      ..moveTo(3.6, 14)
      ..arcToPoint(const Offset(20.4, 14), radius: const Radius.circular(8.4)),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round,
  );
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(1.8, 12.4, 3.8, 7.4), const Radius.circular(1.6)), fill);
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18.4, 12.4, 3.8, 7.4), const Radius.circular(1.6)), fill);
  c.drawPath(
    Path()
      ..moveTo(11.55, 20.6)
      ..cubicTo(9.8, 19.3, 7.7, 19.0, 6.7, 19.3)
      ..lineTo(6.7, 12.6)
      ..cubicTo(7.9, 12.1, 9.8, 12.5, 11.55, 14.0)
      ..close()
      ..moveTo(12.45, 20.6)
      ..cubicTo(14.2, 19.3, 16.3, 19.0, 17.3, 19.3)
      ..lineTo(17.3, 12.6)
      ..cubicTo(16.1, 12.1, 14.2, 12.5, 12.45, 14.0)
      ..close(),
    fill,
  );
}

void main() {
  test('render app icon', () async {
    final art = await _load('assets/brand/icon_foreground.png');
    final bounds = await _opaqueBounds(art);
    const full = Rect.fromLTWH(0, 0, 1024, 1024);

    // iOS / legacy / Play: glow + artwork, opaque.
    await _save('$_out/icon.png', 1024, 1024, (c) {
      _glow(c, full, full);
      _artwork(c, art, bounds, full, _artworkWidth);
    });
    await _save('store/play_icon_512.png', 512, 512, (c) {
      c.scale(0.5);
      _glow(c, full, full);
      _artwork(c, art, bounds, full, _artworkWidth);
    });

    // Android adaptive: the launcher shows the middle 72 of 108 units, and the
    // foreground is inset 16% by the generated XML. Both are laid out so the
    // visible result matches icon.png.
    const visible = Rect.fromLTWH(1024 * 18 / 108, 1024 * 18 / 108, 1024 * 72 / 108, 1024 * 72 / 108);
    await _save('$_out/icon_background.png', 1024, 1024, (c) => _glow(c, visible, full));
    // The foreground image is drawn into the inner 68% (16% inset each side);
    // the visible window is 72/108 of the layer.
    const inset = 0.16;
    final windowInImage = (72 / 108) / (1 - 2 * inset);
    await _save('$_out/icon_foreground.png', 1024, 1024, (c) {
      final box = Rect.fromCenter(center: full.center, width: 1024 * windowInImage, height: 1024 * windowInImage);
      _artwork(c, art, bounds, box, _artworkWidth);
    });

    // Themed icon: the glyph, white on transparent, sized like the artwork.
    await _save('$_out/icon_monochrome.png', 1024, 1024, (c) {
      final side = 1024 * windowInImage * 0.74;
      c.translate((1024 - side) / 2, (1024 - side) / 2 - side * 0.04);
      c.scale(side / 24);
      notificationGlyph(c, const Color(0xFFFFFFFF));
    });
  });
}
