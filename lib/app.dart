import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/cloud/analytics.dart';
import 'core/cloud/cloud.dart';
import 'core/settings.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/system_bars.dart';
import 'core/theme/theme_reveal.dart';
import 'data/repository.dart';
import 'features/home/home_screen.dart';
import 'features/notifications/push.dart';
import 'features/notifications/local_notifications.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/player/player_controller.dart';
import 'features/splash/splash_screen.dart';
import 'widgets/brand_logo.dart';

class UrduAudioQuranApp extends ConsumerWidget {
  const UrduAudioQuranApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp(
      title: 'Urdu Audio Quran',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      // Switching in the app is animated by ThemeReveal; the theme itself swaps at once.
      themeAnimationDuration: Duration.zero,
      scrollBehavior: const _PlainScroll(),
      navigatorObservers: [_ScreenViews()],
      builder: (context, child) => ThemeReveal(child: SystemBars(child: child!)),
      home: const _Root(),
    );
  }
}

/// Splash first (while data loads), then Home. The splash logo flies on an
/// arc into its place in Home's bar, shrinking as it goes, while the rest of
/// the splash fades away over Home. With Reduce Motion it is a plain fade.
class _Root extends ConsumerStatefulWidget {
  const _Root();

  @override
  ConsumerState<_Root> createState() => _RootState();
}

class _RootState extends ConsumerState<_Root> with SingleTickerProviderStateMixin {
  late final AnimationController _handoff = AnimationController(vsync: this);
  bool _splashDone = false;
  bool _homeShown = false;
  bool _splashGone = false;
  late bool _onboarding = needsOnboarding(ref);
  RectTween? _path;

  @override
  void initState() {
    super.initState();
    // Warm up: load the surah list and create the player behind the splash.
    ref.read(surahsProvider);
    ref.read(playerProvider);
    // Online parts start once the first frame is up, entirely in the background.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cloud = ref.read(cloudProvider)..start();
      // Firebase messages: shown while the app is open, and taps routed.
      cloud.ready.then((ok) {
        if (ok) push.start();
      });
      // Learns whether a notification launched the app.
      localNotifications.start();
    });
    _handoff.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      LogoHandoff.flying.value = false;
      setState(() => _splashGone = true);
    });
  }

  @override
  void dispose() {
    _handoff.dispose();
    super.dispose();
  }

  void _onOnboardingDone() {
    // Home's own logo puts itself together after onboarding.
    LogoHandoff.landed = false;
    analytics.screen('home');
    setState(() => _onboarding = false);
  }

  void _onSplashDone() {
    _splashDone = true;
    _maybeHandOff();
  }

  void _maybeHandOff() {
    if (!_splashDone || _homeShown || !ref.read(surahsProvider).hasValue) return;
    final from = LogoHandoff.rectOf(LogoHandoff.splash);
    final fly = from != null && !MediaQuery.disableAnimationsOf(context);
    LogoHandoff.landed = fly;
    if (!_onboarding) analytics.screen('home');
    if (fly) LogoHandoff.flying.value = true;
    setState(() => _homeShown = true);
    if (!fly) {
      _handoff
        ..duration = const Duration(milliseconds: 300)
        ..forward();
      return;
    }
    // Home is laid out on the next frame; only then is the bar logo's spot known.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final to = LogoHandoff.rectOf(_onboarding ? LogoHandoff.onboarding : LogoHandoff.home);
      if (to != null) setState(() => _path = MaterialRectArcTween(begin: from, end: to));
      _handoff
        ..duration = Duration(milliseconds: to == null ? 300 : 820)
        ..forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(surahsProvider, (_, next) {
      if (next.hasValue) _maybeHandOff();
    });
    final path = _path;
    return IgnorePointer(
      ignoring: _homeShown && !_splashGone,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_homeShown)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: kEaseOut,
              transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
              child: _onboarding
                  ? OnboardingScreen(key: const ValueKey('onboarding'), onDone: _onOnboardingDone)
                  : const HomeScreen(key: ValueKey('home')),
            ),
          if (!_splashGone)
            FadeTransition(
              key: const ValueKey('splash'),
              // The splash clears early, so Home is there to receive the logo.
              opacity: ReverseAnimation(
                CurvedAnimation(
                  parent: _handoff,
                  curve: path == null ? kEaseOut : const Interval(0, 0.45, curve: kEaseOut),
                ),
              ),
              child: SplashScreen(onDone: _onSplashDone),
            ),
          if (path != null && !_splashGone)
            AnimatedBuilder(
              animation: _handoff,
              builder: (context, child) =>
                  Positioned.fromRect(rect: path.transform(Curves.easeInOutCubicEmphasized.transform(_handoff.value))!, child: child!),
              child: const FittedBox(child: BrandLogo(size: 196, assemble: false)),
            ),
        ],
      ),
    );
  }
}

/// A screen_view for every named route, and for Home when it is back on top.
class _ScreenViews extends NavigatorObserver {
  void _log(Route<dynamic>? r) {
    if (r == null || r is! PageRoute) return;
    final name = r.settings.name;
    if (name != null && name != '/') {
      analytics.screen(name);
    } else if (r.isFirst) {
      analytics.screen('home');
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _log(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _log(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _log(newRoute);
}

/// Scrolling stops at the ends: no bounce (iOS) and no stretch or glow
/// (Android), on every list in the app.
class _PlainScroll extends MaterialScrollBehavior {
  const _PlainScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const ClampingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
