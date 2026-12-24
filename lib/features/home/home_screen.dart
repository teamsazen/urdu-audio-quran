import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../core/cloud/analytics.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/chrome.dart';
import '../../widgets/common.dart';
import '../../widgets/star_mark.dart';
import '../insights/insights_screen.dart';
import '../notifications/notifications.dart';
import '../notifications/local_notifications.dart';
import '../player/mini_player.dart';
import '../player/player_controller.dart';
import '../reader/reader_screen.dart';
import '../scenes/scene_backdrop.dart';
import '../search/search_engine.dart';
import '../settings/settings_screen.dart';
import '../../core/settings.dart';
import 'app_shortcuts.dart';
import '../update/app_updater.dart';
import 'first_launch_note.dart';
import 'moments.dart';
import 'surah_tile.dart';

enum _Filter { all, meccan, medinan }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _searchKey = GlobalKey();
  String _query = '';
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    _search.addListener(() {
      if (_search.text != _query) setState(() => _query = _search.text);
    });
    _focus.addListener(() => setState(() {}));
    // The one-time note about the text, once Home has settled after the splash.
    // Then, at most once a day, a quiet check for a newer version in the store.
    Future.delayed(const Duration(milliseconds: 900), () async {
      if (!mounted) return;
      final prefs = ref.read(prefsProvider);
      await maybeShowFirstLaunchNote(context, prefs);
      // Opened from a notification: the surah is playing, or the update is
      // being handled; no other prompts now.
      if (_fromNotification) return;
      if (mounted) await checkForAppUpdate(context, prefs);
      if (mounted) await maybeAskForNotificationsInContext(context, ref);
    });
    // A notification tapped before Home was up, or while the app is open.
    surahToOpen.addListener(_onSurahRequest);
    updateRequested.addListener(_onUpdateRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onSurahRequest();
      _onUpdateRequest();
    });
  }

  bool _fromNotification = false;

  /// Opens a notification's surah in the reader, playing: back to Home first,
  /// so it never stacks on whatever screen was open.
  Future<void> _onSurahRequest() async {
    final n = surahToOpen.value;
    if (n == null || !mounted) return;
    surahToOpen.value = null;
    final surahs = await ref.read(surahsProvider.future);
    if (!mounted || n < 1 || n > surahs.length) return;
    _fromNotification = true;
    final s = surahs[n - 1];
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    _cancelSearch();
    analytics.surahOpen(s.number, 'notification');
    // Resumes if this surah is already loaded, otherwise starts it.
    ref.read(playerProvider.notifier).play(s);
    nav.push(ReaderScreen.route(s, autoplay: false));
  }

  /// An "update" notification was tapped: check the store now.
  Future<void> _onUpdateRequest() async {
    if (!updateRequested.value || !mounted) return;
    updateRequested.value = false;
    _fromNotification = true;
    await checkForAppUpdate(context, ref.read(prefsProvider), force: true);
  }

  @override
  void dispose() {
    surahToOpen.removeListener(_onSurahRequest);
    updateRequested.removeListener(_onUpdateRequest);
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _open(Surah s, {Duration? at, String source = 'list', Rect? from}) {
    final q = _query.trim();
    if (q.isNotEmpty && (source == 'list' || source == 'search_text')) {
      analytics.searchResultOpen(kind: source == 'list' ? 'surah' : 'text', surah: s.number, queryLength: q.length);
    }
    analytics.surahOpen(s.number, q.isNotEmpty && source == 'list' ? 'search_surah' : source);
    _focus.unfocus();
    Navigator.of(context).push(ReaderScreen.route(s, startAt: at, from: from));
  }

  /// Where a row sits on screen, for the page to grow out of it.
  static Rect? _rectOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _cancelSearch() {
    _search.clear();
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(searchEngineProvider);
    final searching = _focus.hasFocus || _query.isNotEmpty;
    // Focused with nothing typed yet: the page stays put under a blur; tapping
    // the blur leaves search. Once there's a query, results take the page.
    final showResults = _query.trim().isNotEmpty;
    return PopScope(
      // An open search is transient state: the first back closes it.
      canPop: !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelSearch();
      },
      child: LargeTitlePage(
        title: 'Urdu Audio Quran',
        keyboardDismiss: true,
        // Assembles itself softly once Home is up, then every few seconds the
        // headphones give one tiny settle.
        // Arriving from the splash, the logo flies in already put together.
        leading: HandoffSlot(
          child: BrandLogo(
            key: LogoHandoff.home,
            size: 40,
            idle: true,
            assemble: !LogoHandoff.landed,
            delay: const Duration(milliseconds: 250),
            duration: const Duration(milliseconds: 900),
          ),
        ),
        overlay: _SearchScrim(visible: searching && !showResults, anchor: _searchKey, onTap: _cancelSearch),
        actions: [
          BarButton(
            icon: CupertinoIcons.chart_bar_alt_fill,
            size: 23,
            tooltip: 'Insights',
            onTap: () => Navigator.of(context).push(InsightsScreen.route()),
          ),
          BarButton(icon: CupertinoIcons.gear_alt, size: 25, tooltip: 'Settings', onTap: () => Navigator.of(context).push(SettingsScreen.route())),
        ],
        bottomBar: MiniPlayer(onOpen: (s) => _open(s, source: 'mini_player')),
        slivers: engine == null ? const [] : _content(context, engine, showResults),
      ),
    );
  }

  List<Widget> _content(BuildContext context, SurahSearchEngine engine, bool searching) {
    // [searching] here means results are showing.
    final playback = ref.watch(playerProvider);
    final query = _query.trim();
    var matches = engine.search(query);
    if (query.isEmpty && _filter != _Filter.all) {
      matches = matches.where((m) => m.surah.isMeccan == (_filter == _Filter.meccan)).toList();
    }
    final urduQuery = hasArabicScript(query) && normalizeUrduText(query).length >= 2;
    // Quiet extras: moments and app pages/settings found by name.
    final moments = searching ? momentsMatching(query) : const <int>[];
    final shortcuts = searching ? shortcutsMatching(query) : const <AppShortcut>[];
    final nothing = matches.isEmpty && moments.isEmpty && shortcuts.isEmpty && !urduQuery;
    const bottom = 24.0;
    var firstHeader = true;
    EdgeInsets headerPad() {
      final top = firstHeader ? 20.0 : 24.0;
      firstHeader = false;
      return EdgeInsets.fromLTRB(kGutter + 4, top, kGutter + 4, 8);
    }

    return [
      SliverToBoxAdapter(
        child: _SearchField(key: _searchKey, controller: _search, focus: _focus, onCancel: _cancelSearch),
      ),
      if (!searching) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kGutter, 20, kGutter, 0),
            child: _ContinueCard(surah: playback.surah ?? engine.surahs.first, onOpen: (s) => _open(s, source: 'continue')),
          ),
        ),
        const SliverToBoxAdapter(child: SectionHeader('Moments')),
        SliverToBoxAdapter(
          child: MomentsRow(surahs: engine.surahs, onOpen: (s) => _open(s, source: 'moments')),
        ),
        SliverToBoxAdapter(
          child: SectionHeader(
            'All surahs',
            trailing: Text('${matches.length}', style: Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: kTabular)),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
            child: AppSegmented<_Filter>(
              value: _filter,
              options: const {_Filter.all: 'All', _Filter.meccan: 'Makki', _Filter.medinan: 'Madani'},
              onChanged: (f) => setState(() => _filter = f),
            ),
          ),
        ),
      ] else ...[
        if (moments.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader('Moments', padding: headerPad())),
          SliverToBoxAdapter(
            child: MomentsRow(surahs: engine.surahs, only: moments, onOpen: (s) => _open(s, source: 'moments')),
          ),
        ],
        if (shortcuts.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader('In the app', padding: headerPad())),
          SliverToBoxAdapter(
            child: ShortcutResults(items: shortcuts, onLeave: _focus.unfocus),
          ),
        ],
        if (matches.isNotEmpty)
          SliverToBoxAdapter(
            child: SectionHeader('Surahs', padding: headerPad(), trailing: _Count(matches.length)),
          )
        else if (moments.isEmpty && shortcuts.isEmpty)
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
      SliverList.builder(
        itemCount: matches.length,
        itemBuilder: (context, i) {
          final m = matches[i];
          final current = playback.surah?.number == m.surah.number;
          return SurahTile(
            key: ValueKey(m.surah.number),
            surah: m.surah,
            current: current,
            playing: current && playback.playing,
            matchedVia: m.matchedVia,
            first: i == 0,
            last: i == matches.length - 1,
            onTap: () => _open(m.surah, from: _rectOf(context)),
          );
        },
      ),
      if (urduQuery) ..._translationResults(context, query),
      if (query.isNotEmpty && nothing) SliverToBoxAdapter(child: _EmptyState(query: query)),
      SliverToBoxAdapter(child: SizedBox(height: bottom)),
    ];
  }

  List<Widget> _translationResults(BuildContext context, String query) {
    final index = ref.watch(translationIndexProvider);
    final surahs = ref.watch(surahsProvider).value ?? const [];
    final hits = index.value == null ? const <IndexedLine>[] : searchTranslation(index.value!, query);
    return [
      SliverToBoxAdapter(
        child: SectionHeader(
          'In the translation',
          trailing: index.isLoading
              ? SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 1.6, color: context.palette.inkMuted))
              : _Count(hits.length, capped: hits.length >= 60),
        ),
      ),
      if (!index.isLoading && hits.isEmpty) SliverToBoxAdapter(child: _EmptyState(query: query)),
      SliverList.builder(
        itemCount: hits.length,
        itemBuilder: (context, i) {
          final h = hits[i];
          final s = surahs[h.surah - 1];
          return TranslationHitTile(
            line: h,
            surah: s,
            query: query,
            first: i == 0,
            last: i == hits.length - 1,
            onTap: () => _open(s, at: Duration(milliseconds: (h.start * 1000).round()), source: 'search_text'),
          );
        },
      ),
    ];
  }
}

class _Count extends StatelessWidget {
  const _Count(this.n, {this.capped = false});

  final int n;
  final bool capped;

  @override
  Widget build(BuildContext context) =>
      Text('$n${capped ? '+' : ''}', style: Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: kTabular));
}

// The hero card wears the app icon's deep emerald, with its gold, so the first
// thing on Home carries the brand. Light text in both themes.
const _heroLight = [Color(0xFF14735C), Color(0xFF0A4536)];
const _heroDark = [Color(0xFF145846), Color(0xFF0A2C24)];
const _heroInk = Color(0xFFFFFBF2);
const _heroGold = Color(0xFFE4C57E);

/// "Pick up where you left off": the loaded surah, its progress, one action.
class _ContinueCard extends ConsumerWidget {
  const _ContinueCard({required this.surah, required this.onOpen});

  final Surah surah;
  final void Function(Surah) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final playback = ref.watch(playerProvider);
    final controller = ref.read(playerProvider.notifier);
    final loaded = playback.surah?.number == surah.number;
    final playing = loaded && playback.playing;
    final eyebrow = playing ? 'Now playing' : (loaded ? 'Continue listening' : 'Start here');

    final hero = Theme.of(context).brightness == Brightness.dark ? _heroDark : _heroLight;

    return Pressable(
      onTap: () => onOpen(surah),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kRadiusCard),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: hero),
        ),
        child: Stack(
          children: [
            // While the surah plays, the scene moves behind the card under a
            // light wash of the card's own green (a little deeper towards the
            // bottom right, behind the time left), so the light text stays
            // crisp and the scene still clearly shows.
            Positioned.fill(
              child: SceneLayer(
                on: playing,
                alignment: const Alignment(0, -0.1),
                wash: (look) => LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [hero[0].withValues(alpha: 0.58), look.tinted(0.35), hero[1].withValues(alpha: 0.62)],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The brand star, large and faint, tucked into the corner.
                  Positioned(right: -56, top: -56, child: StarMark(size: 200, color: _heroGold.withValues(alpha: 0.14), strokeWidth: 1.4)),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          _ProgressTile(surah: surah, loaded: loaded),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  eyebrow,
                                  style: t.labelSmall!.copyWith(color: _heroGold, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  surah.english,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleLarge!.copyWith(color: _heroInk),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Surah ${surah.number} · ${surah.meaning}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodySmall!.copyWith(color: _heroInk.withValues(alpha: 0.72)),
                                ),
                              ],
                            ),
                          ),
                          // Same bars as the playing row in the list; still while paused.
                          if (loaded) ...[const SizedBox(width: 12), EqualizerBars(active: playing, color: _heroGold, size: 18)],
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          SizedBox(
                            width: 128,
                            child: PillButton(
                              height: 40,
                              background: _heroInk,
                              foreground: const Color(0xFF0A4536),
                              icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              label: playing ? 'Pause' : (loaded ? 'Resume' : 'Play'),
                              onTap: loaded ? controller.toggle : () => controller.play(surah, from: Duration.zero),
                            ),
                          ),
                          const Spacer(),
                          _TimeLeft(surah: surah, loaded: loaded),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The surah's tile, its border doubling as the progress: the line starts at
/// the middle of the left edge, runs round clockwise, and closes when the
/// surah has played to the end.
class _ProgressTile extends ConsumerWidget {
  const _ProgressTile({required this.surah, required this.loaded});

  final Surah surah;
  final bool loaded;

  static const size = 64.0;

  Widget _tile(double f) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      foregroundPainter: _BorderProgress(f),
      child: GlyphTile(glyph: surah.glyph, size: size, background: Colors.white.withValues(alpha: 0.10), foreground: _heroInk),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!loaded) return Semantics(label: 'Not started', child: _tile(0));
    final controller = ref.read(playerProvider.notifier);
    final total = ref.watch(playerProvider.select((s) => s.duration));
    return StreamBuilder<Duration>(
      stream: controller.player.positionStream,
      builder: (context, snap) {
        final pos = snap.data ?? controller.position;
        final f = total.inMilliseconds == 0 ? 0.0 : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
        return Semantics(label: '${(f * 100).round()}% played', child: _tile(f));
      },
    );
  }
}

class _BorderProgress extends CustomPainter {
  _BorderProgress(this.fraction);

  final double fraction;
  static const _stroke = 2.5;

  /// Rounded-rect outline starting at the middle of the left edge, going up
  /// (clockwise), back to where it began.
  static Path outline(Size size) {
    const inset = _stroke / 2;
    final r = Rect.fromLTWH(inset, inset, size.width - _stroke, size.height - _stroke);
    const c = kRadiusInput - inset;
    return Path()
      ..moveTo(r.left, r.center.dy)
      ..lineTo(r.left, r.top + c)
      ..arcToPoint(Offset(r.left + c, r.top), radius: const Radius.circular(c))
      ..lineTo(r.right - c, r.top)
      ..arcToPoint(Offset(r.right, r.top + c), radius: const Radius.circular(c))
      ..lineTo(r.right, r.bottom - c)
      ..arcToPoint(Offset(r.right - c, r.bottom), radius: const Radius.circular(c))
      ..lineTo(r.left + c, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - c), radius: const Radius.circular(c))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline(size);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = Colors.white.withValues(alpha: 0.16);
    canvas.drawPath(path, track);
    if (fraction <= 0) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..color = _heroGold;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * fraction), line);
    }
  }

  @override
  bool shouldRepaint(_BorderProgress old) => old.fraction != fraction;
}

class _TimeLeft extends ConsumerWidget {
  const _TimeLeft({required this.surah, required this.loaded});

  final Surah surah;
  final bool loaded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: kTabular, color: _heroInk.withValues(alpha: 0.72));
    if (!loaded) return Text(formatLength(surah.duration), style: style);
    final controller = ref.read(playerProvider.notifier);
    final total = ref.watch(playerProvider.select((s) => s.duration));
    return StreamBuilder<Duration>(
      stream: controller.player.positionStream,
      builder: (context, snap) {
        final left = total - (snap.data ?? controller.position);
        return Text(left <= Duration.zero ? 'Finished' : '${formatLength(left)} left', style: style);
      },
    );
  }
}

/// Frosted scrim over everything below the search field while it is focused
/// and empty. Tapping it leaves search.
class _SearchScrim extends StatefulWidget {
  const _SearchScrim({required this.visible, required this.anchor, required this.onTap});

  final bool visible;
  final GlobalKey anchor;
  final VoidCallback onTap;

  @override
  State<_SearchScrim> createState() => _SearchScrimState();
}

class _SearchScrimState extends State<_SearchScrim> {
  double _top = 0;

  void _measure() {
    final box = widget.anchor.currentContext?.findRenderObject() as RenderBox?;
    final me = context.findRenderObject() as RenderBox?;
    if (box == null || me == null || !box.attached || !me.attached) return;
    final top = (me.globalToLocal(box.localToGlobal(Offset(0, box.size.height))).dy + 4).clamp(0.0, double.infinity);
    if ((top - _top).abs() > 0.5) setState(() => _top = top);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visible) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _measure() : null);
    final p = context.palette;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedOpacity(
          opacity: widget.visible ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          curve: kEaseOut,
          child: Padding(
            padding: EdgeInsets.only(top: _top),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: ColoredBox(color: p.background.withValues(alpha: 0.45), child: const SizedBox.expand()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({super.key, required this.controller, required this.focus, required this.onCancel});

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final active = focus.hasFocus || controller.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 0),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 40,
              decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(kRadiusInput)),
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  Icon(Icons.search_rounded, color: p.inkMuted, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      enableSuggestions: false,
                      cursorColor: p.accent,
                      style: t.bodyLarge,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: 'Surah, number or Urdu word',
                        hintStyle: t.bodyLarge!.copyWith(color: p.inkMuted),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => controller.text.isEmpty
                        ? const SizedBox(width: 10)
                        : GestureDetector(
                            onTap: controller.clear,
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(Icons.cancel_rounded, color: p.inkFaint, size: 18, semanticLabel: 'Clear'),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          // iOS-style Cancel slides in while searching.
          AnimatedSize(
            duration: kStateDuration,
            curve: kEaseOut,
            child: active
                ? GestureDetector(
                    onTap: onCancel,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: Text('Cancel', style: t.bodyLarge!.copyWith(color: p.accent)),
                        ),
                      ),
                    ),
                  )
                : const SizedBox(height: 44),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 56, 40, 0),
      child: Column(
        children: [
          Icon(Icons.search_rounded, size: 44, color: p.inkFaint),
          const SizedBox(height: 12),
          Text('No results for “$query”', style: t.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            'Try a surah’s name, its number, or a word in Urdu to search inside the translation.',
            style: t.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
