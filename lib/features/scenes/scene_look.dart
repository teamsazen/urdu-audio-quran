import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import 'scene.dart';

/// How content sits on a scene: a dark tint taken from the scene's own
/// colours, laid over the video only as strongly as each part of it needs,
/// and light text with a highlight in the scene's opposite colour.
///
/// The numbers come from measuring both videos (18 frames each, by height
/// band):
///
/// * Rain is slate green and mostly dark; only the sky, about 15–40% down,
///   gets bright (clouds up to near white, p90 luminance 0.52). Elsewhere p90
///   stays under 0.23. Highlight: warm gold, against the cool greens.
/// * Birds is deep olive: twigs and narrow leaves against dark bokeh, dark
///   all over (p90 luminance at most 0.06, the brightest sunlit leaf 0.26),
///   so it needs only a light tint and shows the most. Highlight: soft amber,
///   the warm late-afternoon light, standing clear of the greens.
///
/// Each wash is the least tint that keeps light text at about 4.5:1 over the
/// band's p90 brightness, so as much of the scene shows as can.
@immutable
class SceneLook {
  const SceneLook({required this.tint, required this.wash, required this.palette});

  /// The scene's darkest common tone.
  final Color tint;

  /// Tint strength down a full-height screen, at [washStops].
  final List<double> wash;

  static const washStops = [0.0, 0.15, 0.42, 0.7, 1.0];

  final Palette palette;

  /// The tint at [alpha] (0–1).
  Color tinted(double alpha) => tint.withValues(alpha: alpha);

  /// A full-height wash, top to bottom.
  LinearGradient get screenWash => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [for (final a in wash) tinted(a)],
        stops: washStops,
      );

  /// A wash for a short bar (a list row, the mini player): strongest under
  /// the text on the left, opening up on the right.
  LinearGradient get barWash => LinearGradient(colors: [tinted(0.74), tinted(0.6), tinted(0.32)], stops: const [0, 0.5, 1]);

  /// The app's theme in this scene's colours.
  ThemeData get theme => buildTheme(Brightness.dark, palette: palette);

  static SceneLook? of(Scene s) => switch (s) {
        Scene.off => null,
        Scene.rain => rain,
        Scene.birds => birds,
      };

  static const _rainTint = Color(0xFF0D1713);
  static const _birdsTint = Color(0xFF0D0E05);

  static const rain = SceneLook(
    tint: _rainTint,
    wash: [0.45, 0.68, 0.62, 0.45, 0.42],
    palette: Palette(
      background: _rainTint,
      surface: Color(0x1FFFFFFF),
      sunken: Color(0x29FFFFFF),
      line: Color(0x33F1F5F2),
      ink: Color(0xFFF1F5F2),
      inkMuted: Color(0xFFC2CDC7),
      inkFaint: Color(0x9EF1F5F2),
      accent: Color(0xFFF3C76E),
      onAccent: Color(0xFF241A06),
      accentSoft: Color(0x8C0D1713),
      pressed: Color(0x1AFFFFFF),
      brand: Color(0xFFD2AE62),
    ),
  );

  static const birds = SceneLook(
    tint: _birdsTint,
    wash: [0.32, 0.34, 0.36, 0.34, 0.32],
    palette: Palette(
      background: _birdsTint,
      surface: Color(0x1FFFFFFF),
      sunken: Color(0x29FFFFFF),
      line: Color(0x33F6F4E8),
      ink: Color(0xFFF6F4E8),
      inkMuted: Color(0xFFD3D1BD),
      inkFaint: Color(0x9EF6F4E8),
      accent: Color(0xFFFFC07A),
      onAccent: Color(0xFF2A1704),
      accentSoft: Color(0x8C0D0E05),
      pressed: Color(0x1AFFFFFF),
      brand: Color(0xFFD2AE62),
    ),
  );
}
