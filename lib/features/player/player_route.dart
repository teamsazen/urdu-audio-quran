import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Where the mini player sits on every page with one: a pill, inset from the
/// sides by a share of the screen width, just above the home indicator.
/// The mini player lays itself out from these same numbers.
abstract final class MiniBar {
  static const height = 64.0;
  static const maxWidth = 420.0;

  static double inset(double screenWidth) => (screenWidth * 0.15).clamp(20.0, 72.0);

  static Rect rect(Size screen, EdgeInsets padding) {
    final w = math.min(screen.width - 2 * inset(screen.width), maxWidth);
    final bottom = math.max(padding.bottom, 8.0);
    return Rect.fromLTWH((screen.width - w) / 2, screen.height - bottom - height, w, height);
  }
}

/// The reader's route: the page grows out of the mini player (or out of the
/// row that was tapped) and always shrinks back into the mini player, like a
/// now-playing screen.
class PlayerRoute<T> extends PageRoute<T> {
  PlayerRoute({required this.builder, this.origin, this.swap = false, super.settings});

  final WidgetBuilder builder;

  /// Where the page grows from; the mini player's spot when null.
  final Rect? origin;

  /// Replacing the page with the next surah: a quick cross-fade in place.
  final bool swap;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Duration get transitionDuration => swap ? const Duration(milliseconds: 260) : const Duration(milliseconds: 480);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 420);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final gesture = navigator?.userGestureInProgress ?? false;
    if (swap && !gesture && animation.status != AnimationStatus.reverse) return FadeTransition(opacity: animation, child: child);
    return _Grow(route: this, animation: animation, child: child);
  }
}

/// The page revealed through a rounded window that grows from [PlayerRoute]'s
/// origin to the full screen (and back down into the mini player), fading in
/// over the first part so the small bar seems to open up into the page.
class _Grow extends StatelessWidget {
  const _Grow({required this.route, required this.animation, required this.child});

  final PlayerRoute<dynamic> route;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final mini = MiniBar.rect(size, MediaQuery.paddingOf(context));
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = animation.value;
        if (v >= 1) return child!;
        final gesture = route.navigator?.userGestureInProgress ?? false;
        final closing = gesture || animation.status == AnimationStatus.reverse;
        // Under the finger the page moves 1:1; on its own it eases.
        final t = gesture ? v : (closing ? Curves.easeInOutCubic.transform(v) : kEaseOut.transform(v));
        final from = closing ? mini : (route.origin ?? mini);
        final fromRadius = closing || route.origin == null ? MiniBar.height / 2 : kRadiusCard;
        final rect = Rect.lerp(from, Offset.zero & size, t)!;
        final radius = fromRadius * (1 - t);
        return ClipRRect(
          clipper: _WindowClipper(rect, radius),
          child: Opacity(opacity: Curves.easeOut.transform((t / 0.35).clamp(0.0, 1.0)), child: child),
        );
      },
    );
  }
}

class _WindowClipper extends CustomClipper<RRect> {
  _WindowClipper(this.rect, this.radius);

  final Rect rect;
  final double radius;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  bool shouldReclip(_WindowClipper old) => old.rect != rect || old.radius != radius;
}
