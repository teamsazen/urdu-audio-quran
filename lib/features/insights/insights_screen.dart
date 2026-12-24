import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cloud/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/chrome.dart';
import '../../widgets/common.dart';
import '../reader/reader_screen.dart';
import 'insights_store.dart';

const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// Listening insights: this week, streaks, the journey through the 114 surahs,
/// when you listen and what you return to. Everything is computed on the phone.
class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(settings: const RouteSettings(name: 'insights'), builder: (_) => const InsightsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(insightsProvider);
    final surahs = ref.watch(surahsProvider).value ?? const <Surah>[];
    const bottom = 32.0;

    if (stats.isEmpty) {
      return LargeTitlePage(
        title: 'Insights',
        showBack: true,
        slivers: const [SliverFillRemaining(hasScrollBody: false, child: _Empty())],
      );
    }

    return LargeTitlePage(
      title: 'Insights',
      showBack: true,
      slivers: [
        SliverList.list(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(kGutter, 4, kGutter, 12), child: _Encouragement(stats: stats, surahs: surahs)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: kGutter), child: _WeekCard(stats: stats)),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.symmetric(horizontal: kGutter), child: _StatGrid(stats: stats)),
            const SectionHeader('Your journey'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: kGutter), child: _JourneyCard(stats: stats)),
            const SectionHeader('When you listen'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: kGutter), child: _PartsOfDayCard(stats: stats)),
            if (surahs.isNotEmpty && stats.top(1).isNotEmpty) ...[
              const SectionHeader('Most listened'),
              _TopSurahs(stats: stats, surahs: surahs),
            ],
            const SizedBox(height: 8),
            const SectionFooter('Your listening history stays on this phone. Nothing is uploaded.'),
            SizedBox(height: bottom),
          ],
        ),
      ],
    );
  }
}

/// Asks before clearing all listening history, in the app's blurred sheet.
/// Lives in Settings → Insights.
Future<void> confirmResetInsights(BuildContext context, WidgetRef ref) async {
  final yes = await showAppSheet<bool>(
    context,
    builder: (c) {
      final error = Theme.of(c).colorScheme.error;
      return SheetBody(
        leading: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: error.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(Icons.restart_alt_rounded, size: 32, color: error),
        ),
        title: 'Reset your insights?',
        message: 'This clears your listening time, streaks and most listened surahs on this phone. It can’t be undone.',
        primary: PillButton(label: 'Reset insights', background: error, foreground: Colors.white, onTap: () => Navigator.pop(c, true)),
        secondary: PillButton(label: 'Keep them', filled: false, onTap: () => Navigator.pop(c, false)),
      );
    },
  );
  if (yes != true) return;
  HapticFeedback.mediumImpact();
  ref.read(insightsProvider.notifier).reset();
  analytics.insightsReset();
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Insights reset')));
  }
}

String _short(int seconds) => formatLength(Duration(seconds: seconds));

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: context.palette.surface, borderRadius: BorderRadius.circular(kRadiusCard)),
        child: child,
      );
}

// ── This week ────────────────────────────────────────────────────────────────

class _WeekCard extends StatefulWidget {
  const _WeekCard({required this.stats});

  final ListeningStats stats;

  @override
  State<_WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends State<_WeekCard> {
  int _selected = 6; // today

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final days = widget.stats.lastDays(7);
    final week = widget.stats.weekTotal();
    final last = widget.stats.weekTotal(weeksAgo: 1);
    final diff = week - last;
    final maxDay = days.map((d) => d.$2).fold(0, (a, b) => a > b ? a : b);
    final (selDay, selSecs) = days[_selected];
    final selLabel = _selected == 6 ? 'Today' : (_selected == 5 ? 'Yesterday' : _dayNames[selDay.weekday - 1]);

    final compare = last == 0
        ? 'Your first week of listening'
        : diff.abs() < 60
            ? 'About the same as last week'
            : '${_short(diff.abs())} ${diff > 0 ? 'more' : 'less'} than last week';

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Last 7 days', style: t.labelSmall!.copyWith(color: p.accent, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(_short(week), style: t.headlineSmall!.copyWith(fontFeatures: kTabular)),
          const SizedBox(height: 2),
          Row(
            children: [
              if (last > 0 && diff.abs() >= 60) ...[
                Icon(diff > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 14, color: diff > 0 ? p.accent : p.inkMuted),
                const SizedBox(width: 2),
              ],
              Expanded(child: Text(compare, style: t.bodySmall)),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, (day, secs)) in days.indexed)
                  Expanded(
                    child: _Bar(
                      fraction: maxDay == 0 ? 0 : secs / maxDay,
                      label: _dayLetters[day.weekday - 1],
                      selected: i == _selected,
                      semantics: '${_dayNames[day.weekday - 1]}: ${_short(secs)}',
                      onTap: () {
                        if (i == _selected) return;
                        HapticFeedback.selectionClick();
                        setState(() => _selected = i);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(height: 0.5, color: p.line),
          const SizedBox(height: 12),
          Swap(
            value: _selected,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(selLabel, style: t.bodyMedium),
                const Spacer(),
                Text(selSecs == 0 ? 'No listening' : _short(selSecs), style: t.titleSmall!.copyWith(fontFeatures: kTabular)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction, required this.label, required this.selected, required this.semantics, required this.onTap});

  final double fraction;
  final String label;
  final bool selected;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                // Bars grow up from the baseline once, when the card appears.
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction),
                  duration: const Duration(milliseconds: 500),
                  curve: kEaseOut,
                  builder: (context, f, _) => FractionallySizedBox(
                    heightFactor: f.clamp(0.0, 1.0) * 0.94 + 0.06,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 22,
                      decoration: BoxDecoration(
                        color: fraction == 0 ? p.sunken : (selected ? p.accent : p.accent.withValues(alpha: 0.32)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(label, style: t.labelSmall!.copyWith(color: selected ? p.ink : p.inkMuted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ── Stat tiles ───────────────────────────────────────────────────────────────

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final streak = stats.currentStreak();
    String days(int n) => n == 1 ? '1 day' : '$n days';
    final tiles = [
      (Icons.local_fire_department_rounded, days(streak), 'Current streak'),
      (Icons.emoji_events_rounded, days(stats.longestStreak), 'Longest streak'),
      (Icons.headphones_rounded, _short(stats.totalSeconds), 'Total listening'),
      (Icons.timelapse_rounded, _short(stats.averagePerActiveDay), 'Average a day'),
    ];
    return Column(
      children: [
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _Tile(icon: tiles[r * 2].$1, value: tiles[r * 2].$2, label: tiles[r * 2].$3)),
                const SizedBox(width: 12),
                Expanded(child: _Tile(icon: tiles[r * 2 + 1].$1, value: tiles[r * 2 + 1].$2, label: tiles[r * 2 + 1].$3)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: _Card(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon),
            const SizedBox(height: 14),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge!.copyWith(fontFeatures: kTabular)),
            const SizedBox(height: 2),
            Text(label, style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}

// ── Journey through the 114 ──────────────────────────────────────────────────

class _JourneyCard extends StatelessWidget {
  const _JourneyCard({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final heard = stats.surahsHeard;
    final done = stats.surahsCompleted;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$heard', style: t.headlineSmall!.copyWith(fontFeatures: kTabular)),
              const SizedBox(width: 6),
              Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('of 114 surahs listened to', style: t.bodyMedium)),
            ],
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: heard / 114),
            duration: const Duration(milliseconds: 600),
            curve: kEaseOut,
            builder: (context, f, _) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                children: [
                  Container(height: 8, color: p.sunken),
                  FractionallySizedBox(widthFactor: f, child: Container(height: 8, color: p.accent.withValues(alpha: 0.32))),
                  FractionallySizedBox(widthFactor: f * (heard == 0 ? 0 : done / heard), child: Container(height: 8, color: p.accent)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Legend(color: p.accent, label: '$done heard to the end'),
              const SizedBox(width: 16),
              _Legend(color: p.accent.withValues(alpha: 0.32), label: '${heard - done} started'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: kTabular)),
        ],
      );
}

// ── Parts of the day ─────────────────────────────────────────────────────────

class _PartsOfDayCard extends StatelessWidget {
  const _PartsOfDayCard({required this.stats});

  final ListeningStats stats;

  static const _parts = [
    (Icons.wb_twilight_rounded, 'Morning'),
    (Icons.wb_sunny_rounded, 'Afternoon'),
    (Icons.nights_stay_outlined, 'Evening'),
    (Icons.bedtime_rounded, 'Night'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final parts = stats.partsOfDay;
    final total = parts.fold(0, (a, b) => a + b);
    final best = parts.indexOf(parts.reduce((a, b) => a > b ? a : b));
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You listen most in the ${_parts[best].$2.toLowerCase()}', style: t.titleMedium),
          const SizedBox(height: 14),
          for (final (i, (icon, name)) in _parts.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              children: [
                Icon(icon, size: 18, color: i == best ? p.accent : p.inkMuted),
                const SizedBox(width: 10),
                SizedBox(width: 84, child: Text(name, style: t.bodyMedium!.copyWith(color: i == best ? p.ink : p.inkMuted))),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: total == 0 ? 0 : parts[i] / total),
                    duration: const Duration(milliseconds: 600),
                    curve: kEaseOut,
                    builder: (context, f, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Stack(
                        children: [
                          Container(height: 6, color: p.sunken),
                          FractionallySizedBox(widthFactor: f, child: Container(height: 6, color: i == best ? p.accent : p.accent.withValues(alpha: 0.32))),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 40,
                  child: Text(
                    total == 0 ? '0%' : '${(parts[i] * 100 / total).round()}%',
                    textAlign: TextAlign.right,
                    style: t.bodySmall!.copyWith(fontFeatures: kTabular),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Most listened ────────────────────────────────────────────────────────────

class _TopSurahs extends StatelessWidget {
  const _TopSurahs({required this.stats, required this.surahs});

  final ListeningStats stats;
  final List<Surah> surahs;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final top = stats.top(5);
    final most = top.first.$2;
    return InsetGroup(
      dividerIndent: 72,
      children: [
        for (final (i, (n, secs)) in top.indexed)
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              highlightColor: p.pressed,
              onTap: () => Navigator.of(context).push(ReaderScreen.route(surahs[n - 1], autoplay: false)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                child: Row(
                  children: [
                    SizedBox(width: 14, child: Text('${i + 1}', style: t.labelSmall!.copyWith(fontFeatures: kTabular))),
                    const SizedBox(width: 6),
                    GlyphTile(glyph: surahs[n - 1].glyph, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(surahs[n - 1].english, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall)),
                              Text(_short(secs), style: t.bodySmall!.copyWith(fontFeatures: kTabular)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: secs / most,
                              minHeight: 4,
                              color: i == 0 ? p.accent : p.accent.withValues(alpha: 0.32),
                              backgroundColor: p.sunken,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Empty ────────────────────────────────────────────────────────────────────

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 40, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // A preview of the week chart, waiting to be filled.
          SizedBox(
            height: 64,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final h in const [0.35, 0.6, 0.45, 0.8, 0.55, 1.0, 0.7])
                  Container(
                    width: 12,
                    height: 64 * h,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(4)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Your listening, in numbers', style: t.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            'Play any surah and your listening time, streaks and favourite surahs will appear here.',
            style: t.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          PillButton(label: 'Start listening', icon: Icons.play_arrow_rounded, height: 44, onTap: () => Navigator.of(context).maybePop()),
        ],
      ),
    );
  }
}

// ── Encouragement ────────────────────────────────────────────────────────────

/// One warm line at the top of Insights, built from the listener's own
/// numbers. A different one is picked each time the page opens.
class _Encouragement extends StatefulWidget {
  const _Encouragement({required this.stats, required this.surahs});

  final ListeningStats stats;
  final List<Surah> surahs;

  @override
  State<_Encouragement> createState() => _EncouragementState();
}

class _EncouragementState extends State<_Encouragement> {
  late final int _seed = math.Random().nextInt(1 << 30);

  /// (line, optional source) for everything the numbers can honestly say.
  List<(String, String?)> _lines() {
    final st = widget.stats;
    final out = <(String, String?)>[];
    out.add(('Instead of music, you chose the Quran for ${_short(st.totalSeconds)}.', null));
    final week = st.weekTotal();
    if (week >= 60) out.add(('${_short(week)} with the Quran in the last 7 days. May it bring light to your heart.', null));
    final streak = st.currentStreak();
    if (streak >= 2) {
      out.add(('$streak days in a row. The most beloved deeds to Allah are those done regularly, even if small.', 'Sahih al-Bukhari'));
    }
    final heard = st.surahsHeard;
    if (heard >= 2) out.add(('$heard of 114 surahs have reached your ears and your heart. Keep going.', null));
    if (widget.surahs.isNotEmpty && st.completed.isNotEmpty) {
      final best = st.completed.entries.reduce((a, b) => a.value >= b.value ? a : b);
      if (best.value >= 2) out.add(('You have listened to ${widget.surahs[best.key - 1].english} to the very end ${best.value} times.', null));
    }
    final parts = st.partsOfDay;
    final top = parts.indexOf(parts.reduce(math.max));
    if (parts[top] > 0) {
      out.add((
        switch (top) {
          0 => 'You listen most in the morning: a beautiful way to begin the day.',
          1 => 'You make time for the Quran in the middle of the day. That is a gift.',
          2 => 'Your evenings are with the Quran: a calm close to a busy day.',
          _ => 'Most of your listening is at night: a peaceful way to end the day.',
        },
        null,
      ));
    }
    out.add(('Every word you hear is a step closer to understanding the Quran.', null));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lines = _lines();
    final (line, source) = lines[_seed % lines.length];
    const ink = Color(0xFFFFFBF2), gold = Color(0xFFE4C57E);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kRadiusCard),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? const [Color(0xFF145846), Color(0xFF0A2C24)] : const [Color(0xFF14735C), Color(0xFF0A4536)],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote_rounded, color: gold, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line, style: t.titleMedium!.copyWith(color: ink, height: 1.35, fontFeatures: kTabular)),
                if (source != null) ...[
                  const SizedBox(height: 6),
                  Text(source, style: t.labelSmall!.copyWith(color: gold)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
