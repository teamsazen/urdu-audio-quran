import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/cloud/analytics.dart';
import '../../core/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/system_bars.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import '../player/mini_player.dart' show ProgressGlyph;
import '../player/player_controller.dart';
import '../player/player_route.dart';
import '../scenes/scene.dart';
import '../scenes/scene_backdrop.dart';
import '../scenes/scene_look.dart';
import '../scenes/scene_sheet.dart';
import '../settings/settings_sheet.dart';
import 'segment_view.dart';

/// A surah's Urdu translation, highlighted word by word as it is recited.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.surah, this.startAt, this.autoplay = true});

  final Surah surah;

  /// Start playback here (e.g. from a translation search hit).
  final Duration? startAt;

  /// Start playing on open unless this surah is already loaded in the player.
  final bool autoplay;

  /// A plain platform route: screen transitions stay native (edge swipe on iOS,
  /// predictive back on Android). The surah glyph flies in as a hero.
  /// Grows out of the mini player, or out of [from] (the row that was
  /// tapped), and shrinks back into the mini player. [swap] replaces the page
  /// in place, for the next surah.
  static Route<void> route(Surah s, {Duration? startAt, bool autoplay = true, Rect? from, bool swap = false}) => PlayerRoute(
        settings: RouteSettings(name: 'reader', arguments: s.number),
        origin: from,
        swap: swap,
        builder: (_) => ReaderScreen(surah: s, startAt: startAt, autoplay: autoplay),
      );

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final _items = ItemScrollController();
  final _positions = ItemPositionsListener.create();
  final _activeWord = ValueNotifier<int>(-1);
  StreamSubscription<Duration>? _posSub;
  Transcript? _transcript;
  int _activeSegment = -1;
  bool _follow = true;
  bool _userDragging = false;
  bool _didInitialJump = false;

  /// The surah's name flies in from the row only when the page opens at its
  /// top (the surah starts from the beginning), and only on the way in: from
  /// the mini player, mid-surah, or when closing, the page just grows/shrinks.
  bool _hero = false;
  Animation<double>? _routeAnimation;
  DateTime _pinUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _pinning = false;

  Surah get surah => widget.surah;

  @override
  void initState() {
    super.initState();
    final controller = ref.read(playerProvider.notifier);
    _posSub = controller.finePosition.listen(_onPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoplay());
    final pos = controller.position;
    final midway = widget.startAt != null || (_isLoaded && pos > const Duration(seconds: 1));
    _hero = !midway;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeAnimation != null) return;
    final route = ModalRoute.of(context);
    _hero = _hero && route is PlayerRoute && route.origin != null && !route.swap;
    _routeAnimation = route?.animation?..addStatusListener(_onRouteStatus);
  }

  void _onRouteStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed && _hero) setState(() => _hero = false);
  }

  NavBarOverride? _navBar;

  /// After the frame: the bar's colour lives above the navigator.
  void _syncNavBar(SceneLook? look) {
    if (_navBar?.color == look?.tint) return;
    final old = _navBar;
    final next = look == null ? null : NavBarOverride(look.tint);
    _navBar = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old?.hide();
      if (mounted && _navBar == next) next?.show();
    });
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _navBar?.hide();
    _posSub?.cancel();
    _activeWord.dispose();
    super.dispose();
  }

  bool get _isLoaded => ref.read(playerProvider).surah?.number == surah.number;

  void _maybeAutoplay() {
    final controller = ref.read(playerProvider.notifier);
    if (widget.startAt != null) {
      controller.play(surah, from: widget.startAt);
    } else if (widget.autoplay && !_isLoaded) {
      controller.play(surah, from: Duration.zero);
    }
  }

  void _onPosition(Duration d) {
    final t = _transcript;
    if (t == null || !_isLoaded) return;
    // A hair of look-ahead makes the highlight land with the voice, not after it.
    final w = t.wordAt(d.inMilliseconds / 1000 + 0.06);
    if (w == _activeWord.value) return;
    _activeWord.value = w;
    final seg = w < 0 ? 0 : t.segmentOfWord(w);
    if (seg != _activeSegment) {
      _activeSegment = seg;
      // The first ayah plays with the surah's header still in view; following
      // starts from the second one.
      if (_follow && !_userDragging && seg > 0) _scrollToSegment(seg);
    }
  }

  void _scrollToSegment(int seg, {bool jump = false}) {
    if (!_items.isAttached) return;
    // Item 0 is the header; segments start at 1. Keep the active line in the upper third.
    if (jump) {
      _items.jumpTo(index: seg + 1, alignment: 0.22);
    } else {
      _items.scrollTo(index: seg + 1, alignment: 0.22, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    }
  }

  /// Changing the text size reflows every line, and the list only keeps its
  /// first visible item in place, so the line being recited drifts away (and a
  /// follow scroll already under way lands where the old heights were). While
  /// the words ease to their new size, hold the active line where following
  /// keeps it.
  void _pinActiveLine() {
    _pinUntil = DateTime.now().add(const Duration(milliseconds: 320));
    if (_pinning) return;
    _pinning = true;
    void tick(Duration _) {
      if (!mounted) {
        _pinning = false;
        return;
      }
      if (_follow && !_userDragging && _activeSegment > 0) _scrollToSegment(_activeSegment, jump: true);
      if (DateTime.now().isBefore(_pinUntil)) {
        WidgetsBinding.instance.addPostFrameCallback(tick);
        WidgetsBinding.instance.scheduleFrame();
      } else {
        _pinning = false;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(tick);
  }

  bool _onScrollNotification(ScrollNotification n) {
    if (n is UserScrollNotification) {
      final dragging = n.direction != ScrollDirection.idle;
      _userDragging = dragging;
      if (dragging && _follow && ref.read(playerProvider).playing && _isLoaded) setState(() => _follow = false);
    }
    return false;
  }

  void _resumeFollow() {
    analytics.followResume(surah.number);
    HapticFeedback.selectionClick();
    setState(() => _follow = true);
    if (_activeSegment > 0) {
      _scrollToSegment(_activeSegment);
    } else if (_activeSegment == 0 && _items.isAttached) {
      _items.scrollTo(index: 0, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    }
  }

  void _onWordTap(Word w) {
    analytics.wordTap(surah.number);
    HapticFeedback.selectionClick();
    ref.read(playerProvider.notifier).play(surah, from: Duration(milliseconds: (w.start * 1000).round()));
    setState(() => _follow = true);
  }

  @override
  Widget build(BuildContext context) {
    final transcript = ref.watch(transcriptProvider(surah.number));
    final playback = ref.watch(playerProvider);
    final urduSize = ref.watch(settingsProvider.select((s) => s.urduSize));
    final loaded = playback.surah?.number == surah.number;
    final media = MediaQuery.paddingOf(context);

    ref.listen(playerProvider.select((s) => s.surah), (prev, next) {
      if (next == null || next.number == surah.number) return;
      _activeWord.value = -1;
      _activeSegment = -1;
      // The player moved on from this surah (autoplay or next/previous): follow it,
      // so the words on screen always match the voice.
      if (prev?.number == surah.number && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pushReplacement(ReaderScreen.route(next, autoplay: false, swap: true));
      }
    });

    ref.listen(settingsProvider.select((s) => s.urduSize), (prev, next) {
      if (prev != next) _pinActiveLine();
    });

    // With a scene, the whole page takes the scene's dark look (light words,
    // the scene's highlight), and so does the Android navigation bar.
    final look = SceneLook.of(ref.watch(sceneProvider.select((v) => v.scene)));
    _syncNavBar(look);

    return SceneThemed(
      on: true,
      child: Builder(
        builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle(Theme.of(context).brightness, navBar: look?.tint),
          child: Scaffold(
            body: Stack(
              children: [
                // The chosen scene fills the page behind the words, under a tint of
                // its own colours: just strong enough everywhere the words can be
                // (see SceneLook) that the light text keeps its contrast.
                Positioned.fill(child: SceneLayer(on: true, wash: (look) => look.screenWash, alignment: const Alignment(0, -0.3))),
                transcript.when(
                  loading: () => const SizedBox.shrink(),
                  error: (e, _) => _LoadError(onRetry: () => ref.invalidate(transcriptProvider(surah.number))),
                  data: (t) {
                    _transcript = t;
                    if (!_didInitialJump) {
                      _didInitialJump = true;
                      // Opening the surah that is already playing: start at the current line.
                      final pos = widget.startAt ?? (loaded ? ref.read(playerProvider.notifier).position : null);
                      if (pos != null && pos > const Duration(seconds: 1)) {
                        final w = t.wordAt(pos.inMilliseconds / 1000);
                        if (w >= 0) {
                          _activeWord.value = loaded ? w : -1;
                          _activeSegment = t.segmentOfWord(w);
                          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSegment(_activeSegment, jump: true));
                        }
                      }
                    }
                    return NotificationListener<ScrollNotification>(
                      onNotification: _onScrollNotification,
                      child: ScrollablePositionedList.builder(
                        itemScrollController: _items,
                        itemPositionsListener: _positions,
                        physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        padding: EdgeInsets.only(top: media.top + 52, bottom: media.bottom + 270),
                        itemCount: t.segments.length + 2,
                        itemBuilder: (context, i) {
                          if (i == 0) return _SurahHeader(surah: surah, hero: _hero);
                          if (i == t.segments.length + 1) return _EndOfSurah(surah: surah);
                          final seg = t.segments[i - 1];
                          return SegmentView(
                            key: ValueKey(seg.index),
                            segment: seg,
                            activeWord: _activeWord,
                            tracking: loaded,
                            fontSize: urduSize,
                            onWordTap: _onWordTap,
                            playing: loaded && playback.playing,
                          );
                        },
                      ),
                    );
                  },
                ),
                // No bar on top, so the scene shows to the very edge: only a soft
                // fade under the status bar, and a small floating back button.
                Positioned(left: 0, right: 0, top: 0, height: media.top + 44, child: const IgnorePointer(child: _TopFade())),
                Positioned(left: 12, top: media.top + 4, child: const _FloatingBack()),
                Positioned.fill(
                  child: _Controls(
                    surah: surah,
                    loaded: loaded,
                    showFollow: !_follow && loaded && playback.playing,
                    onFollow: _resumeFollow,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 40, color: p.inkFaint),
            const SizedBox(height: 12),
            Text('Couldn’t open the text', style: t.titleMedium),
            const SizedBox(height: 4),
            Text('The audio still plays. Try loading the text again.', style: t.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            PillButton(label: 'Try again', filled: false, height: 40, onTap: onRetry),
          ],
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah, required this.hero});

  final Surah surah;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 12, kGutter, 20),
      child: Column(
        children: [
          HeroMode(
            enabled: hero,
            child: Hero(
              tag: 'glyph-${surah.number}',
              child: Material(
                type: MaterialType.transparency,
                child: Text(surah.glyph, textDirection: TextDirection.ltr, style: glyphStyle(80, p.ink)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(surah.english, style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(surah.meaning, style: t.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            'Surah ${surah.number} · ${surah.isMeccan ? 'Makki' : 'Madani'} · ${surah.ayahs} ayahs · ${formatLength(surah.duration)}',
            style: t.bodySmall!.copyWith(fontFeatures: kTabular),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Container(height: 0.5, color: p.line)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('سورۃ ${surah.urdu}', style: urduStyle(20, p.inkMuted, height: 1.6), textDirection: TextDirection.rtl),
              ),
              Expanded(child: Container(height: 0.5, color: p.line)),
            ],
          ),
        ],
      ),
    );
  }
}

class _EndOfSurah extends ConsumerWidget {
  const _EndOfSurah({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final surahs = ref.watch(surahsProvider).value;
    final next = surahs != null && surah.number < 114 ? surahs[surah.number] : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 32, kGutter, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('End of ${surah.english}', style: t.bodyMedium, textAlign: TextAlign.center),
          if (next != null) ...[
            const SizedBox(height: 16),
            Pressable(
              onTap: () => Navigator.of(context).pushReplacement(ReaderScreen.route(next, swap: true)),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(kRadiusCard)),
                child: Row(
                  children: [
                    GlyphTile(glyph: next.glyph, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Up next', style: t.labelSmall!.copyWith(color: p.accent, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(next.english, style: t.titleMedium),
                          Text(next.meaning, style: t.bodySmall),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: p.inkFaint),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The round back button floating over the page's top left corner, frosted
/// so it reads over the words and the scene alike.
class _FloatingBack extends StatelessWidget {
  const _FloatingBack();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: Pressable(
        onTap: () => Navigator.of(context).maybePop(),
        scale: 0.9,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // Barely there: just enough to hold the arrow over bright
                // words or a bright patch of the scene.
                color: p.background.withValues(alpha: 0.22),
              ),
              child: Icon(Icons.arrow_back_rounded, size: 22, color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the status bar readable over text scrolling under it.
class _TopFade extends StatelessWidget {
  const _TopFade();

  @override
  Widget build(BuildContext context) {
    final bg = context.palette.background;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg.withValues(alpha: 0.7), bg.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

/// Whether the player panel is tucked away into its small bar, remembered
/// while the app runs so the next surah's page opens the same way.
bool _panelTucked = false;

/// The player, docked at the bottom on a frosted panel with rounded top
/// corners: a grab handle, the surah and the page's two settings (text size,
/// background), then the scrubber, then previous, play and next.
///
/// Swiping the panel down tucks it away, on this same page, into a small bar
/// like the mini player (the words stay open behind it); tapping the bar or
/// swiping it up brings the full panel back. Both follow the finger.
class _Controls extends ConsumerStatefulWidget {
  const _Controls({required this.surah, required this.loaded, required this.showFollow, required this.onFollow});

  final Surah surah;
  final bool loaded;
  final bool showFollow;
  final VoidCallback onFollow;

  @override
  ConsumerState<_Controls> createState() => _ControlsState();
}

class _ControlsState extends ConsumerState<_Controls> with SingleTickerProviderStateMixin {
  /// 1: the full panel; 0: tucked into the small bar.
  late final AnimationController _open = AnimationController(vsync: this, value: _panelTucked ? 0 : 1);

  /// The full panel's natural height, measured whenever it is fully open
  /// (a close estimate until then, if the page opens tucked away).
  double? _measured;

  double get _fullHeight => _measured ?? 236 + MediaQuery.paddingOf(context).bottom;

  static const _radius = 28.0;

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  double get _travel => math.max(_fullHeight - MiniBar.height, 160);

  void _onDrag(DragUpdateDetails d) => _open.value -= d.delta.dy / _travel;

  void _settle(double velocity) {
    final open = velocity < -500 || (velocity <= 500 && _open.value > 0.5);
    _to(open);
  }

  void _to(bool open) {
    _panelTucked = !open;
    final spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 420, ratio: 1);
    _open.animateWith(SpringSimulation(spring, _open.value, open ? 1 : 0, 0));
  }

  void _onMeasured(double h) {
    if (mounted && (_measured == null || (h - _measured!).abs() > 0.5)) setState(() => _measured = h);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final mini = MiniBar.rect(size, MediaQuery.paddingOf(context));
    return AnimatedBuilder(
      animation: _open,
      builder: (context, _) {
        final t = _open.value.clamp(0.0, 1.0);
        final full = t >= 1;
        final left = mini.left * (1 - t);
        final width = size.width + (mini.width - size.width) * (1 - t);
        final bottom = (size.height - mini.bottom) * (1 - t);
        final height = full ? _fullHeight : _fullHeight + (MiniBar.height - _fullHeight) * (1 - t);
        final topRadius = _radius + (MiniBar.height / 2 - _radius) * (1 - t);
        final bottomRadius = MiniBar.height / 2 * (1 - t);
        final radius = BorderRadius.vertical(top: Radius.circular(topRadius), bottom: Radius.circular(bottomRadius));
        final fullOpacity = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
        final barOpacity = ((0.6 - t) / 0.6).clamp(0.0, 1.0);
        return Stack(
          children: [
            Positioned(left: 0, right: 0, bottom: bottom + height + 12, child: Center(child: _followPill(context))),
            Positioned(
              left: left,
              width: width,
              bottom: bottom,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: t < 0.5 ? () => _to(true) : null,
                onVerticalDragStart: (_) => _open.stop(),
                onVerticalDragUpdate: _onDrag,
                onVerticalDragEnd: (d) => _settle(d.primaryVelocity ?? 0),
                onVerticalDragCancel: () => _settle(0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    // Floating once tucked away, like the mini player.
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25 * (1 - t)), blurRadius: 24, offset: const Offset(0, 8))],
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        height: full ? null : height,
                        decoration: BoxDecoration(
                          color: context.palette.background.withValues(alpha: 0.82),
                          borderRadius: radius,
                          border: Border.all(color: context.palette.line, width: 0.5),
                        ),
                        child: full
                            ? _SizeReporter(onHeight: _onMeasured, child: _fullPanel(context))
                            : Stack(
                                clipBehavior: Clip.hardEdge,
                                children: [
                                  // The full panel keeps its own size and fades;
                                  // the window around it does the shrinking.
                                  if (fullOpacity > 0)
                                    Positioned(
                                      top: 0,
                                      left: -left,
                                      width: size.width,
                                      height: _fullHeight,
                                      child: IgnorePointer(child: Opacity(opacity: fullOpacity, child: _fullPanel(context))),
                                    ),
                                  if (barOpacity > 0)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: MiniBar.height,
                                      child: IgnorePointer(ignoring: t > 0.5, child: Opacity(opacity: barOpacity, child: _bar(context))),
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
        );
      },
    );
  }

  Widget _followPill(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 150),
      switchInCurve: kEaseOut,
      transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.95, end: 1.0).animate(a), child: c)),
      child: widget.showFollow
          ? Pressable(
              key: const ValueKey('follow'),
              onTap: widget.onFollow,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: ShapeDecoration(
                  color: p.accent,
                  shape: const StadiumBorder(),
                  shadows: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_downward_rounded, size: 18, color: p.onAccent),
                    const SizedBox(width: 6),
                    Text('Follow along', style: t.labelLarge!.copyWith(color: p.onAccent)),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(key: ValueKey('none')),
    );
  }

  /// The tucked-away bar: the same pieces as the mini player.
  Widget _bar(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final surah = widget.surah;
    final playback = ref.watch(playerProvider);
    final controller = ref.read(playerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
      child: Row(
        children: [
          ProgressGlyph(glyph: surah.glyph),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(surah.english, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                const SizedBox(height: 1),
                Text('Surah ${surah.number}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
              ],
            ),
          ),
          widget.loaded
              ? PlayPauseButton(playing: playback.playing, loading: playback.loading, onTap: controller.toggle, size: 44, filled: false)
              : PlayPauseButton(playing: false, loading: false, onTap: () => controller.play(surah, from: Duration.zero), size: 44, filled: false),
          BarButton(icon: Icons.skip_next_rounded, size: 28, tooltip: 'Next surah', onTap: surah.number < 114 ? () => controller.skip(1) : null),
        ],
      ),
    );
  }

  Widget _fullPanel(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final surah = widget.surah;
    final playback = ref.watch(playerProvider);
    final controller = ref.read(playerProvider.notifier);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottom + 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The grab handle.
          Container(
            width: 36,
            height: 5,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: p.inkFaint, borderRadius: BorderRadius.circular(3)),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(surah.english, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleMedium),
                    const SizedBox(height: 1),
                    Text('Surah ${surah.number} · ${surah.meaning}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _RoundButton(
                icon: Icons.text_fields_rounded,
                tooltip: 'Text size',
                onTap: () {
                  analytics.readerSettingsOpen(surah.number);
                  showTextSizeSheet(context);
                },
              ),
              const SizedBox(width: 8),
              _RoundButton(icon: Icons.landscape_rounded, tooltip: 'Background', onTap: () => showSceneSheet(context)),
            ],
          ),
          AnimatedSize(
            duration: kStateDuration,
            curve: kEaseOut,
            child: widget.loaded
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 14),
                      _SeekBar(total: playback.duration),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          BarButton(tooltip: 'Previous surah', size: 34, onTap: () => controller.skip(-1), icon: Icons.skip_previous_rounded),
                          const SizedBox(width: 28),
                          // The main control: the same bare glyph as its
                          // neighbours, only larger.
                          PlayPauseButton(playing: playback.playing, loading: playback.loading, onTap: controller.toggle, size: 72, filled: false),
                          const SizedBox(width: 28),
                          BarButton(
                            tooltip: 'Next surah',
                            size: 34,
                            onTap: surah.number < 114 ? () => controller.skip(1) : null,
                            icon: Icons.skip_next_rounded,
                          ),
                        ],
                      ),
                    ],
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: PillButton(
                        icon: Icons.play_arrow_rounded,
                        label: 'Play ${surah.english}',
                        onTap: () => controller.play(surah, from: Duration.zero),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Reports its child's height after each layout (the full panel's, so the
/// tucking animation knows where it starts).
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReporter(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReporter renderObject) => renderObject.onHeight = onHeight;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _last) {
      _last = h;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
    }
  }
}

/// A button on the player panel (text size, background): a 40 pt target that
/// looks like just its icon.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        scale: 0.9,
        semanticLabel: tooltip,
        child: Container(
          width: 40,
          height: 40,
          // Full-size target, but no visible fill: it reads as just the icon.
          decoration: const BoxDecoration(color: Colors.transparent, shape: BoxShape.circle),
          child: Icon(icon, size: 22, color: p.ink),
        ),
      ),
    );
  }
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar({required this.total});

  final Duration total;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final controller = ref.read(playerProvider.notifier);
    final totalMs = widget.total.inMilliseconds.toDouble();
    final time = t.labelSmall!.copyWith(fontFeatures: kTabular);
    return LivePosition(
      builder: (context, position) {
        final pos = position.inMilliseconds.toDouble();
        final value = (_drag ?? pos).clamp(0.0, totalMs <= 0 ? 1.0 : totalMs);
        return Column(
          children: [
            SizedBox(
              height: 28,
              child: Slider(
                padding: EdgeInsets.zero,
                value: value,
                max: totalMs <= 0 ? 1 : totalMs,
                onChanged: totalMs <= 0 ? null : (v) => setState(() => _drag = v),
                onChangeEnd: (v) {
                  controller.seek(Duration(milliseconds: v.round()));
                  setState(() => _drag = null);
                },
              ),
            ),
            Row(
              children: [
                Text(formatDuration(Duration(milliseconds: value.round())), style: time),
                const Spacer(),
                Text('-${formatDuration(Duration(milliseconds: (totalMs - value).clamp(0, totalMs).round()))}', style: time),
              ],
            ),
          ],
        );
      },
    );
  }
}
