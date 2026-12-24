import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// Keeps the system bars in step with the theme on every screen.
///
/// * Annotates the whole app, so the navigation bar's colour and icon
///   brightness follow light/dark (the bottom-most annotation wins).
/// * On Android, also paints the strip behind the navigation bar in the same
///   colour. Android 15+ ignores the navigation-bar colour (edge-to-edge is
///   enforced), and on older versions this keeps scrolled content from showing
///   through; either way gesture and 3-button bars sit on the app's background.
class SystemBars extends StatelessWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final android = defaultTargetPlatform == TargetPlatform.android;
    final pad = MediaQuery.viewPaddingOf(context);
    return ValueListenableBuilder<NavBarOverride?>(
      valueListenable: NavBarOverride.current,
      builder: (context, over, _) {
        final dark = over != null || b == Brightness.dark;
        final color = over?.color ?? navBarColor(b);
        Widget strip() => IgnorePointer(child: ColoredBox(color: color));
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle(dark ? Brightness.dark : Brightness.light, navBar: color),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (android && pad.bottom > 0) Positioned(left: 0, right: 0, bottom: 0, height: pad.bottom, child: strip()),
              // In landscape a 3-button bar moves to the side.
              if (android && pad.left > 0) Positioned(left: 0, top: 0, bottom: 0, width: pad.left, child: strip()),
              if (android && pad.right > 0) Positioned(right: 0, top: 0, bottom: 0, width: pad.right, child: strip()),
            ],
          ),
        );
      },
    );
  }
}

/// A dark colour for the navigation bar while a screen with its own dark
/// look is showing (the reader over a background scene). The screen that set
/// it clears it; a newer screen's colour is never cleared by an older one.
class NavBarOverride {
  NavBarOverride(this.color);

  final Color color;

  static final current = ValueNotifier<NavBarOverride?>(null);

  void show() => current.value = this;

  void hide() {
    if (current.value == this) current.value = null;
  }
}
