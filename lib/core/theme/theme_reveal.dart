import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings.dart';
import 'app_theme.dart';

/// Animates a theme change: a snapshot of the old theme sits on top while a
/// circle of the new theme grows out from where the user last tapped (the
/// Light/Dark control). With Reduce Motion on, it is a plain cross-fade.
class ThemeReveal extends ConsumerStatefulWidget {
  const ThemeReveal({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ThemeReveal> createState() => _ThemeRevealState();
}

class _ThemeRevealState extends ConsumerState<ThemeReveal> with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _clear();
    });
  ui.Image? _snapshot;
  Offset _origin = Offset.zero;

  @override
  void dispose() {
    _c.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  void _clear() {
    final old = _snapshot;
    setState(() => _snapshot = null);
    old?.dispose();
  }

  Brightness _resolve(ThemeMode m) => switch (m) {
        ThemeMode.light => Brightness.light,
        ThemeMode.dark => Brightness.dark,
        ThemeMode.system => MediaQuery.platformBrightnessOf(context),
      };

  void _onThemeMode(ThemeMode? prev, ThemeMode next) {
    if (prev == null || _resolve(prev) == _resolve(next)) return;
    final box = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null || !box.hasSize) return;
    // Called as the setting changes, before the next frame: the boundary still
    // holds the old theme's pixels.
    final ui.Image image;
    try {
      image = box.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    } on Object {
      return;
    }
    _snapshot?.dispose();
    setState(() => _snapshot = image);
    _c.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsProvider.select((s) => s.themeMode), _onThemeMode);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _origin = e.localPosition,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(key: _boundary, child: widget.child),
          if (_snapshot != null)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, child) {
                  final t = kEaseOut.transform(_c.value);
                  if (reduce) return Opacity(opacity: 1 - t, child: child);
                  return ClipPath(clipper: _HoleClipper(_origin, t), child: child);
                },
                child: RawImage(image: _snapshot, fit: BoxFit.fill),
              ),
            ),
        ],
      ),
    );
  }
}

/// The old-theme snapshot with a growing circular hole in it.
class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper(this.center, this.t);

  final Offset center;
  final double t;

  @override
  Path getClip(Size size) {
    final far = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((c) => (c - center).distance)
        .reduce(math.max);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: far * t));
  }

  @override
  bool shouldReclip(_HoleClipper old) => old.t != t || old.center != center;
}
