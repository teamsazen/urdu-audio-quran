import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// A hand-picked surah for a moment of the day.
class _Moment {
  const _Moment(this.surah, this.title, this.icon, this.light, this.dark, this.keywords);

  final int surah;
  final String title;
  final IconData icon;

  /// Words people might search for to find this moment.
  final List<String> keywords;

  /// Each moment keeps its own colour (top-right → bottom-left), deeper in dark mode.
  final List<Color> light;
  final List<Color> dark;
}

const _moments = [
  _Moment(18, 'Friday', Icons.calendar_today_rounded, [Color(0xFF3B6FD8), Color(0xFF1B3C8F)], [Color(0xFF2A57B8), Color(0xFF0E1F4D)], ['friday', 'jumma', 'jummah', 'juma', 'jumuah']),
  _Moment(67, 'Before sleep', Icons.bedtime_rounded, [Color(0xFF4B3F9E), Color(0xFF241C5C)], [Color(0xFF3B2F86), Color(0xFF15102F)], ['before sleep', 'sleep', 'bedtime', 'night']),
  _Moment(36, 'Heart of the Quran', Icons.favorite_rounded, [Color(0xFFE0567E), Color(0xFF8E2A55)], [Color(0xFFC2416A), Color(0xFF4A1430)], ['heart of the quran', 'heart']),
  _Moment(55, 'Gratitude', Icons.spa_rounded, [Color(0xFF6FA36B), Color(0xFF2F5F3A)], [Color(0xFF4F8A55), Color(0xFF16301D)], ['gratitude', 'grateful', 'thanks', 'thankful', 'favours', 'favors']),
  _Moment(1, 'The Opening', Icons.auto_stories_rounded, [Color(0xFFE2A43C), Color(0xFFA0641A)], [Color(0xFFC88A2A), Color(0xFF4F300B)], ['the opening', 'opening']),
  _Moment(56, 'For provision', Icons.eco_rounded, [Color(0xFF2FA39A), Color(0xFF136159)], [Color(0xFF238A82), Color(0xFF0A302C)], ['for provision', 'provision', 'rizq', 'sustenance', 'wealth']),
];

const _onCard = Color(0xFFFFFBF2);

/// Indices of the moments whose title or keywords match [query] (Latin, ≥ 3 letters).
List<int> momentsMatching(String query) {
  final q = query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (q.length < 3) return const [];
  bool hit(String k) => k.startsWith(q) || k.contains(' $q') || (k.length >= 4 && q.contains(k));
  return [
    for (final (i, m) in _moments.indexed)
      if (hit(m.title.toLowerCase()) || m.keywords.any(hit)) i,
  ];
}

/// Horizontal shelf of moment cards: one layout, each in its own colour, with
/// the surah's calligraphy as the artwork. [only] limits it to some moments
/// (search results).
class MomentsRow extends StatelessWidget {
  const MomentsRow({super.key, required this.surahs, required this.onOpen, this.only});

  final List<Surah> surahs;
  final ValueChanged<Surah> onOpen;
  final List<int>? only;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 156,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: kGutter),
        itemCount: only?.length ?? _moments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final m = _moments[only?[i] ?? i];
          final s = surahs[m.surah - 1];
          return _MomentCard(moment: m, surah: s, onTap: () => onOpen(s));
        },
      ),
    );
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.moment, required this.surah, required this.onTap});

  final _Moment moment;
  final Surah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Pressable(
      onTap: onTap,
      semanticLabel: '${moment.title}: ${surah.english}',
      child: Container(
        width: 148,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kRadiusCard),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: dark ? moment.dark : moment.light),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(moment.icon, size: 18, color: _onCard.withValues(alpha: 0.9)),
                const Spacer(),
                Text(surah.glyph, textDirection: TextDirection.ltr, style: glyphStyle(34, _onCard)),
              ],
            ),
            const Spacer(),
            Text(moment.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall!.copyWith(height: 1.2, color: _onCard)),
            const SizedBox(height: 4),
            Text('${surah.english} · ${formatLength(surah.duration)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall!.copyWith(fontFeatures: kTabular, color: _onCard.withValues(alpha: 0.78))),
          ],
        ),
      ),
    );
  }
}
