import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/palette.dart';

String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes.remainder(60), s = d.inSeconds.remainder(60);
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// "1 hr 4 min", "12 min", "45 sec": durations as a product would say them.
String formatLength(Duration d) {
  if (d.inMinutes < 1) return '${d.inSeconds} sec';
  final h = d.inHours, m = d.inMinutes.remainder(60);
  if (h == 0) return '$m min';
  return m == 0 ? '$h hr' : '$h hr $m min';
}

bool isCupertino(BuildContext context) {
  final p = Theme.of(context).platform;
  return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
}

/// Press feedback for buttons and cards: shrinks to 97% on press-in, in 120 ms.
/// List rows use a background highlight instead (see [GroupRow]).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97, this.haptic = false, this.semanticLabel});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  /// Light impact on tap. Reserve it for actions with an outcome (play, pause).
  final bool haptic;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: enabled
            ? () {
                if (widget.haptic) HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: _down ? kPressDuration : const Duration(milliseconds: 200),
          curve: kEaseOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// A 44-pt round bar button: icon only, opacity feedback, as on iOS nav bars.
class BarButton extends StatefulWidget {
  const BarButton({super.key, required this.icon, required this.onTap, required this.tooltip, this.color, this.size = 24});

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final Color? color;
  final double size;

  @override
  State<BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<BarButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = widget.onTap != null;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: SizedBox.square(
            dimension: 44,
            child: AnimatedOpacity(
              opacity: !enabled ? 0.3 : (_down ? 0.4 : 1),
              duration: kPressDuration,
              child: Icon(widget.icon, size: widget.size, color: widget.color ?? p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's one primary button shape: a filled accent pill.
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap, this.icon, this.filled = true, this.height = 50, this.background, this.foreground});

  final Color? background;
  final Color? foreground;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = foreground ?? (filled ? p.onAccent : p.accent);
    return Pressable(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: ShapeDecoration(color: background ?? (filled ? p.accent : p.accentSoft), shape: const StadiumBorder()),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 22, color: fg), const SizedBox(width: 6)],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelLarge!.copyWith(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square tile holding a surah's calligraphic name: the app's "artwork".
class GlyphTile extends StatelessWidget {
  const GlyphTile({super.key, required this.glyph, this.size = 48, this.heroTag, this.background, this.foreground});

  final Color? background;
  final Color? foreground;
  final String glyph;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Calligraphic names are wide: scale down to fit inside the tile's padding.
    Widget text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(glyph, textDirection: TextDirection.ltr, style: glyphStyle(size * 0.5, foreground ?? p.accent)),
    );
    if (heroTag != null) text = Hero(tag: heroTag!, child: Material(type: MaterialType.transparency, child: text));
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(color: background ?? p.accentSoft, borderRadius: BorderRadius.circular(size >= 56 ? kRadiusInput : kRadiusSmall)),
      alignment: Alignment.center,
      child: text,
    );
  }
}

/// Three bars that bounce while [active]; marks the surah that is loaded.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({super.key, required this.active, required this.color, this.size = 14});

  final bool active;
  final Color color;
  final double size;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  void _sync() {
    final run = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (run && !_c.isAnimating) _c.repeat();
    if (!run && _c.isAnimating) _c.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EqualizerBars old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: widget.size / 4.6,
                  height: widget.size * (_c.isAnimating ? 0.3 + 0.7 * ((math.sin((_c.value + i * 0.29) * 2 * math.pi) + 1) / 2) : const [0.45, 0.8, 0.6][i]),
                  decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(1.5)),
                ),
            ],
          ),
        ),
      );
}

/// Animated play/pause in an accent circle. [size] 64 in the reader, 40 in bars.
class PlayPauseButton extends StatefulWidget {
  const PlayPauseButton({super.key, required this.playing, required this.loading, required this.onTap, this.size = 64, this.filled = true});

  final bool playing;
  final bool loading;
  final VoidCallback onTap;
  final double size;

  /// Accent circle; otherwise a bare ink glyph (mini player).
  final bool filled;

  @override
  State<PlayPauseButton> createState() => _PlayPauseButtonState();
}

class _PlayPauseButtonState extends State<PlayPauseButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: widget.playing ? 1 : 0);

  @override
  void didUpdateWidget(PlayPauseButton old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) widget.playing ? _c.forward() : _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = widget.filled ? p.onAccent : p.ink;
    final iconSize = widget.filled ? widget.size * 0.44 : widget.size * 0.62;
    return Pressable(
      onTap: widget.onTap,
      haptic: true,
      scale: 0.92,
      semanticLabel: widget.playing ? 'Pause' : 'Play',
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: widget.filled ? BoxDecoration(color: p.accent, shape: BoxShape.circle) : null,
        alignment: Alignment.center,
        child: widget.loading && !widget.playing
            ? SizedBox.square(
                dimension: iconSize * 0.7,
                child: CircularProgressIndicator(strokeWidth: 2, strokeCap: StrokeCap.round, color: widget.filled ? p.onAccent : p.inkMuted),
              )
            : AnimatedIcon(icon: AnimatedIcons.play_pause, progress: _c, color: fg, size: iconSize),
      ),
    );
  }
}

/// Minimal transition for a value that changes in place (a speed, a size, an
/// icon): the new value rises a few points into place as the old one fades.
class Swap extends StatelessWidget {
  const Swap({super.key, required this.value, required this.child, this.alignment = Alignment.center});

  /// Identity of what is shown; a change triggers the transition.
  final Object value;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        reverseDuration: const Duration(milliseconds: 120),
        switchInCurve: kEaseOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (cur, prev) => Stack(alignment: alignment, children: [...prev, ?cur]),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(a), child: c),
        ),
        child: KeyedSubtree(key: ValueKey(value), child: child),
      );
}
