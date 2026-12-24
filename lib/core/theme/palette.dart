import 'package:flutter/material.dart';

/// Colour tokens. The rules:
///
/// * One accent, emerald, locked across every screen. It is spent only on the
///   primary action, the active state and progress.
/// * One grey family: warm paper neutrals in light, warm charcoal in dark.
/// * Gold is the brand mark's colour (logo, splash, About) and never UI chrome.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.background,
    required this.surface,
    required this.sunken,
    required this.line,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.pressed,
    required this.brand,
  });

  /// Screen background (matches the native splash, so launch never flashes).
  final Color background;

  /// Cards and grouped lists that sit on [background].
  final Color surface;

  /// Recessed fills: search field, segmented-control track, sheet background.
  final Color sunken;

  /// Hairlines and separators.
  final Color line;
  final Color ink;
  final Color inkMuted;

  /// Words not yet recited, placeholders.
  final Color inkFaint;
  final Color accent;
  final Color onAccent;

  /// Tinted fill behind accent content (icon tiles, the line being recited).
  final Color accentSoft;

  /// Row highlight while a finger is down.
  final Color pressed;

  /// Brand gold, for the eight-pointed star mark only.
  final Color brand;

  static const light = Palette(
    background: Color(0xFFF5F1E8),
    surface: Color(0xFFFFFDF8),
    sunken: Color(0xFFEBE6DA),
    line: Color(0xFFE3DCCD),
    ink: Color(0xFF1D1B17),
    inkMuted: Color(0xFF6E685C),
    inkFaint: Color(0x4D1D1B17),
    accent: Color(0xFF0E6B52),
    onAccent: Color(0xFFFFFDF8),
    accentSoft: Color(0xFFDCEBE2),
    pressed: Color(0x0F1D1B17),
    brand: Color(0xFFB08A3E),
  );

  static const dark = Palette(
    background: Color(0xFF12110F),
    surface: Color(0xFF1D1C19),
    sunken: Color(0xFF282622),
    line: Color(0xFF302E29),
    ink: Color(0xFFF3EFE6),
    inkMuted: Color(0xFFA59E91),
    inkFaint: Color(0x52F3EFE6),
    accent: Color(0xFF5EC29E),
    onAccent: Color(0xFF07241B),
    accentSoft: Color(0xFF1C3229),
    pressed: Color(0x14F3EFE6),
    brand: Color(0xFFD2AE62),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      sunken: c(sunken, other.sunken),
      line: c(line, other.line),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      inkFaint: c(inkFaint, other.inkFaint),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      accentSoft: c(accentSoft, other.accentSoft),
      pressed: c(pressed, other.pressed),
      brand: c(brand, other.brand),
    );
  }
}

extension PaletteContext on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}
