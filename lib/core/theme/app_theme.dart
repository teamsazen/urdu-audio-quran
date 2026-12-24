
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'palette.dart';

const latinFont = 'GoogleSans';
const urduFont = 'Jameel Noori Nastaleeq';
const surahGlyphFont = 'Surah Names';

// ── Layout system ────────────────────────────────────────────────────────────
// Base unit 4. Every screen edge lines up on [kGutter].
//
// Shape lock: actions are pills, containers (cards, grouped lists, sheets'
// inner blocks) are [kRadiusCard], inputs and segmented tracks are
// [kRadiusInput], small tiles and badges are [kRadiusSmall]. Nothing else.
const kGutter = 16.0;
const kRadiusCard = 16.0;
const kRadiusInput = 12.0;
const kRadiusSmall = 8.0;

/// The one ease-out for anything that is not driven by a finger.
const kEaseOut = Cubic(0.23, 1, 0.32, 1);

/// Press feedback timing (lands on press-in).
const kPressDuration = Duration(milliseconds: 120);

/// Standard motion for state changes, sheets, toasts.
const kStateDuration = Duration(milliseconds: 240);

/// Numbers that count or tick never jiggle.
const kTabular = [FontFeature.tabularFigures()];

/// The Latin face is variable: set the weight axis as well as the weight, so
/// bold is real bold rather than synthesised.
TextStyle latin(double size, FontWeight weight, Color color, {double? height, double letterSpacing = 0}) => TextStyle(
      fontFamily: latinFont,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );

/// Urdu text style. Nastaleeq needs generous line height for its tall ascenders.
TextStyle urduStyle(double size, Color color, {double height = 1.9}) => TextStyle(
      fontFamily: urduFont,
      fontSize: size,
      height: height,
      color: color,
    );

/// Indo-Pak Quran face, used only for the huroof-e-muqatta'at.
const quranFont = 'PDMS Saleem Quran';

/// The huroof-e-muqatta'at as the transcripts write them (see
/// transcripts/corrections.json). Only these exact words switch font: other
/// Urdu words with the same marks (تعالیٰ، اعلیٰ) stay in Nastaleeq.
const kMuqattaat = {'الٓمّٓ', 'الٓمّٓصٓ', 'الٓرٰ', 'الٓمّٓرٰ', 'کٓھٰیٰعٓصٓ', 'طٰہٰ', 'طٰسٓمّٓ', 'طٰسٓ', 'یٰسٓ', 'صٓ', 'حٰمٓ', 'عٓسٓقٓ', 'قٓ', 'نٓ'};

final _muqattaatRe = RegExp(kMuqattaat.toList().map(RegExp.escape).join('|'));

/// Whether a transcript word (punctuation and all) is one of the muqatta'at.
bool isMuqattaat(String word) => kMuqattaat.contains(word.replaceAll(RegExp(r'[۔،.,!؟?:؛]+$'), ''));

/// [base] in the Quran face. The face draws small, so it is set larger, with
/// the line height scaled back so lines keep exactly their spacing.
TextStyle quranicStyle(TextStyle base) {
  const k = 1.3;
  return base.copyWith(fontFamily: quranFont, fontSize: (base.fontSize ?? 20) * k, height: (base.height ?? 1.9) / k);
}

/// A line of Urdu text with any muqatta'at in the Quran face.
TextSpan urduSpan(String text, {TextStyle? style}) {
  if (!_muqattaatRe.hasMatch(text)) return TextSpan(text: text, style: style);
  final parts = <InlineSpan>[];
  var at = 0;
  for (final m in _muqattaatRe.allMatches(text)) {
    if (m.start > at) parts.add(TextSpan(text: text.substring(at, m.start)));
    parts.add(TextSpan(text: m[0], style: quranicStyle(style ?? const TextStyle())));
    at = m.end;
  }
  if (at < text.length) parts.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: parts);
}

/// Calligraphic surah name: `surah.glyph` rendered in the Surah Names font.
TextStyle glyphStyle(double size, Color color) => TextStyle(fontFamily: surahGlyphFont, fontSize: size, height: 1, color: color);

/// The app's theme; [palette] swaps in other colours on the same type and
/// shapes (a background scene's look).
ThemeData buildTheme(Brightness brightness, {Palette? palette}) {
  final p = palette ?? (brightness == Brightness.dark ? Palette.dark : Palette.light);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.accent,
    onSecondary: p.onAccent,
    error: brightness == Brightness.dark ? const Color(0xFFFF8A80) : const Color(0xFFB3261E),
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.ink,
    surfaceContainerHighest: p.sunken,
    outline: p.line,
    outlineVariant: p.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: latinFont,
    scaffoldBackgroundColor: p.background,
    splashFactory: NoSplash.splashFactory,
    highlightColor: p.pressed,
    extensions: [p],
  );

  // Type ramp, modelled on the iOS ramp. One display size per screen.
  return base.copyWith(
    textTheme: TextTheme(
      displaySmall: latin(32, FontWeight.w700, p.ink, height: 1.15, letterSpacing: -0.6), // Large Title
      headlineSmall: latin(24, FontWeight.w700, p.ink, height: 1.2, letterSpacing: -0.4), // Title 1
      titleLarge: latin(19, FontWeight.w600, p.ink, height: 1.25, letterSpacing: -0.2), // Title 3
      titleMedium: latin(16, FontWeight.w600, p.ink, height: 1.3), // Headline
      titleSmall: latin(15, FontWeight.w600, p.ink, height: 1.3),
      bodyLarge: latin(16, FontWeight.w400, p.ink, height: 1.4), // Body
      bodyMedium: latin(14, FontWeight.w400, p.inkMuted, height: 1.4), // Subhead
      bodySmall: latin(13, FontWeight.w400, p.inkMuted, height: 1.35), // Footnote
      labelLarge: latin(15, FontWeight.w600, p.ink), // Buttons
      labelMedium: latin(13, FontWeight.w600, p.ink), // Segments, pills
      labelSmall: latin(12, FontWeight.w500, p.inkMuted), // Captions
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: p.ink,
      systemOverlayStyle: overlayStyle(brightness),
    ),
    iconTheme: IconThemeData(color: p.ink, size: 24),
    dividerTheme: DividerThemeData(color: p.line, thickness: 0.5, space: 0.5),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: p.accent,
      inactiveTrackColor: p.sunken,
      thumbColor: p.accent,
      overlayColor: Colors.transparent,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 0, pressedElevation: 0),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : p.sunken),
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.inkFaint,
      dragHandleSize: const Size(36, 5),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(kRadiusCard))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: latin(14, FontWeight.w500, p.background),
      shape: const StadiumBorder(),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(kRadiusSmall)),
      textStyle: latin(12, FontWeight.w500, p.background),
    ),
    // Screen transitions stay the platform's own.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    cupertinoOverrideTheme: CupertinoThemeData(brightness: brightness, primaryColor: p.accent),
  );
}

/// Colour behind the Android navigation bar (gesture pill or 3-button bar):
/// the app's own background, light in light theme and dark in dark theme.
/// (minSdk is 28, Android 9, which can draw dark buttons on a light bar.)
Color navBarColor(Brightness b) => (b == Brightness.dark ? Palette.dark : Palette.light).background;

SystemUiOverlayStyle overlayStyle(Brightness b, {Color? navBar}) {
  final nav = navBar ?? navBarColor(b);
  final navIsDark = ThemeData.estimateBrightnessForColor(nav) == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: b == Brightness.dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: b,
    systemNavigationBarColor: nav,
    systemNavigationBarDividerColor: nav,
    systemNavigationBarContrastEnforced: false,
    systemNavigationBarIconBrightness: navIsDark ? Brightness.light : Brightness.dark,
  );
}
