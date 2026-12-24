import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/palette.dart';

/// A floating bottom sheet over a blurred screen: the app's one style for
/// notes and confirmations.
///
/// The screen behind softly blurs while the sheet is up. With [dismissible],
/// tapping the blur, swiping the sheet down or pressing back closes it;
/// without it, only the sheet's own buttons can (used for the one-time note).
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: false, // the blur layer handles taps itself
    barrierColor: Colors.transparent,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: const Duration(milliseconds: 340),
    // No default fade: an Opacity layer above a BackdropFilter holds the blur
    // back until the fade ends. The frame animates the blur and sheet itself.
    transitionBuilder: (context, animation, secondary, child) => child,
    pageBuilder: (ctx, animation, _) => _SheetFrame(animation: animation, dismissible: dismissible, child: Builder(builder: builder)),
  );
}

class _SheetFrame extends StatefulWidget {
  const _SheetFrame({required this.animation, required this.dismissible, required this.child});

  final Animation<double> animation;
  final bool dismissible;
  final Widget child;

  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> with SingleTickerProviderStateMixin {
  /// Extra downward offset while the sheet is being dragged.
  late final AnimationController _drag = AnimationController.unbounded(vsync: this);
  static const _spring = SpringDescription(mass: 1, stiffness: 400, damping: 38);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  void _onDragUpdate(DragUpdateDetails d) {
    final next = _drag.value + d.delta.dy;
    _drag.value = next < 0 ? next * 0.2 : next; // resist dragging up
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v > 700 || _drag.value > 90) {
      _close();
    } else {
      _drag.animateWith(SpringSimulation(_spring, _drag.value, 0, v));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = MediaQuery.disableAnimationsOf(context);
    final enter = CurvedAnimation(parent: widget.animation, curve: kEaseOut, reverseCurve: Curves.easeInCubic);
    final pad = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: widget.dismissible,
      child: Stack(
        children: [
          // The blurred, dimmed screen behind.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.dismissible ? _close : null,
              child: AnimatedBuilder(
                animation: widget.animation,
                builder: (context, _) {
                  // The blur leads: fully in over the first ~40% of the sheet's rise.
                  final t = Curves.easeOut.transform((widget.animation.value / 0.4).clamp(0.0, 1.0));
                  return BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16 * t, sigmaY: 16 * t),
                    child: ColoredBox(color: Colors.black.withValues(alpha: 0.28 * t)),
                  );
                },
              ),
            ),
          ),
          // The sheet: rises from below, can be dragged down.
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: Listenable.merge([enter, _drag]),
              builder: (context, child) {
                final h = MediaQuery.sizeOf(context).height;
                final dy = still ? 0.0 : (1 - enter.value) * h * 0.6 + _drag.value;
                return Opacity(
                  opacity: still ? enter.value : 1,
                  child: Transform.translate(offset: Offset(0, dy), child: child),
                );
              },
              child: GestureDetector(
                onVerticalDragUpdate: widget.dismissible ? _onDragUpdate : null,
                onVerticalDragEnd: widget.dismissible ? _onDragEnd : null,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, pad.bottom + 8),
                  child: Material(
                    color: p.background,
                    borderRadius: BorderRadius.circular(kRadiusCard * 1.75),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height - pad.top - 40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 10),
                          if (widget.dismissible)
                            Container(width: 36, height: 5, decoration: BoxDecoration(color: p.inkFaint, borderRadius: BorderRadius.circular(3)))
                          else
                            const SizedBox(height: 5),
                          Flexible(
                            child: SingleChildScrollView(
                              // Content that grows or shrinks (the text size
                              // sample) eases the sheet to its new height.
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: kEaseOut,
                                alignment: Alignment.topCenter,
                                child: widget.child,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Standard sheet content: an icon or artwork, a title, a message, and up to
/// two stacked pill buttons (primary first).
class SheetBody extends StatelessWidget {
  const SheetBody({
    super.key,
    this.leading,
    required this.title,
    required this.message,
    this.extra,
    required this.primary,
    this.secondary,
  });

  final Widget? leading;
  final String title;
  final String message;

  /// Shown between the message and the buttons.
  final Widget? extra;
  final Widget primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (leading != null) ...[Center(child: leading!), const SizedBox(height: 16)],
          Text(title, style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(message, style: t.bodyLarge!.copyWith(color: context.palette.inkMuted, height: 1.45), textAlign: TextAlign.center),
          if (extra != null) ...[const SizedBox(height: 16), extra!],
          const SizedBox(height: 24),
          primary,
          if (secondary != null) ...[const SizedBox(height: 10), secondary!],
        ],
      ),
    );
  }
}
