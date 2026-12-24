import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/star_mark.dart';
import '../scenes/scene_backdrop.dart';

/// Wraps one row of a virtualised inset-grouped list: the card's rounded
/// corners on the first and last rows, a hairline between rows, and a
/// background highlight while pressed.
class GroupedListRow extends StatelessWidget {
  const GroupedListRow({super.key, required this.child, required this.onTap, required this.first, required this.last, this.dividerIndent = 66, this.background});

  final Widget child;

  /// Drawn behind the row, under its content.
  final Widget? background;
  final VoidCallback onTap;
  final bool first;
  final bool last;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const r = Radius.circular(kRadiusCard);
    final radius = BorderRadius.vertical(top: first ? r : Radius.zero, bottom: last ? r : Radius.zero);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kGutter),
      child: Material(
        color: p.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (background != null) Positioned.fill(child: background!),
            InkWell(
              onTap: onTap,
              highlightColor: p.pressed,
              child: Column(
                children: [
                  if (!first) Padding(padding: EdgeInsets.only(left: dividerIndent), child: Container(height: 0.5, color: p.line)),
                  child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SurahTile extends StatelessWidget {
  const SurahTile({
    super.key,
    required this.surah,
    required this.onTap,
    this.current = false,
    this.playing = false,
    this.matchedVia,
    this.first = false,
    this.last = false,
  });

  final Surah surah;
  final VoidCallback onTap;

  /// Loaded in the player (playing or paused).
  final bool current;
  final bool playing;
  final String? matchedVia;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    // While it plays, the row shows the background scene and takes its
    // colours: light text over the scene's own dark tint.
    final scene = current && playing;
    return Semantics(
      label: 'Surah ${surah.number}, ${surah.english}',
      excludeSemantics: false,
      child: GroupedListRow(
        first: first,
        last: last,
        onTap: onTap,
        background: SceneLayer(on: scene, wash: (look) => look.barWash, alignment: const Alignment(0, -0.2)),
        child: SceneThemed(
          on: scene,
          child: Builder(builder: (context) {
            final p = context.palette;
            final t = Theme.of(context).textTheme;
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: current
                        ? Center(child: EqualizerBars(active: playing, color: p.accent, size: 16))
                        : StarMark(
                            size: 40,
                            color: p.line,
                            strokeWidth: 1.2,
                            child: Text('${surah.number}', style: t.labelSmall!.copyWith(color: p.ink, fontFeatures: kTabular)),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(surah.english,
                            style: t.titleMedium!.copyWith(color: current ? p.accent : p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(
                          matchedVia != null ? 'Matched “$matchedVia”' : '${surah.meaning} · ${surah.ayahs} ayahs',
                          style: t.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Hero(
                    tag: 'glyph-${surah.number}',
                    // Material, so the name doesn't pick up the debug underline in flight.
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(surah.glyph, textDirection: TextDirection.ltr, style: glyphStyle(30, current ? p.accent : p.inkMuted)),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// A line of the Urdu translation that matched a search, with the match marked.
class TranslationHitTile extends StatelessWidget {
  const TranslationHitTile({
    super.key,
    required this.line,
    required this.surah,
    required this.query,
    required this.onTap,
    this.first = false,
    this.last = false,
  });

  final IndexedLine line;
  final Surah surah;
  final String query;
  final VoidCallback onTap;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final base = urduStyle(20, p.ink, height: 1.8);
    return GroupedListRow(
      first: first,
      last: last,
      onTap: onTap,
      dividerIndent: kGutter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(kGutter, 12, kGutter, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('${surah.number}. ${surah.english}', style: t.labelMedium!.copyWith(color: p.accent))),
                Icon(Icons.play_arrow_rounded, size: 16, color: p.inkMuted),
                const SizedBox(width: 2),
                Text(formatDuration(Duration(milliseconds: (line.start * 1000).round())), style: t.labelSmall!.copyWith(fontFeatures: kTabular)),
              ],
            ),
            Text.rich(
              _highlight(line.text, query, base, base.copyWith(color: p.accent, backgroundColor: p.accentSoft)),
              textDirection: TextDirection.rtl,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  static TextSpan _highlight(String text, String query, TextStyle base, TextStyle hit) {
    final q = query.trim();
    final i = q.isEmpty ? -1 : text.indexOf(q);
    if (i < 0) return urduSpan(text, style: base);
    return TextSpan(style: base, children: [
      urduSpan(text.substring(0, i), style: base),
      urduSpan(text.substring(i, i + q.length), style: hit),
      urduSpan(text.substring(i + q.length), style: base),
    ]);
  }
}
