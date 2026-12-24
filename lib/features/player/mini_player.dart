import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../reader/reader_screen.dart';
import '../scenes/scene_backdrop.dart';
import 'player_controller.dart';
import 'player_route.dart';

/// Floating mini player above the home indicator. Tap or swipe up to open the
/// reader; swipe down (or long-press for the menu) to close the player.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, this.onOpen});

  /// Defaults to pushing the reader for the playing surah.
  final ValueChanged<Surah>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surah = ref.watch(playerProvider.select((s) => s.surah));
    return AnimatedSwitcher(
      duration: kStateDuration,
      reverseDuration: const Duration(milliseconds: 180),
      switchInCurve: kEaseOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a), child: c),
      ),
      child: surah == null ? const SizedBox(key: ValueKey('none'), width: double.infinity) : _Card(key: const ValueKey('bar'), surah: surah, onOpen: onOpen ?? (s) => Navigator.of(context).push(ReaderScreen.route(s))),
    );
  }
}

class _Card extends ConsumerStatefulWidget {
  const _Card({super.key, required this.surah, required this.onOpen});

  final Surah surah;
  final ValueChanged<Surah> onOpen;

  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> with SingleTickerProviderStateMixin {
  /// Vertical offset while dragged; settles with a spring.
  late final AnimationController _dy = AnimationController.unbounded(vsync: this);

  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 40);

  @override
  void dispose() {
    _dy.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final next = _dy.value + d.delta.dy;
    // Upward drags rubber-band; downward drags follow the finger.
    _dy.value = next < 0 ? next * 0.35 : next;
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -300 || _dy.value < -24) {
      _dy.animateWith(SpringSimulation(_spring, _dy.value, 0, v));
      widget.onOpen(widget.surah);
    } else if (v > 500 || _dy.value > 48) {
      HapticFeedback.lightImpact();
      _dy.animateWith(SpringSimulation(_spring, _dy.value, 160, v)).whenComplete(() => ref.read(playerProvider.notifier).stop());
    } else {
      _dy.animateWith(SpringSimulation(_spring, _dy.value, 0, v));
    }
  }

  Future<void> _menu() async {
    HapticFeedback.mediumImpact();
    final close = isCupertino(context)
        ? await showCupertinoModalPopup<bool>(
            context: context,
            builder: (c) => CupertinoActionSheet(
              title: Text(widget.surah.english),
              actions: [
                CupertinoActionSheetAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, true), child: const Text('Close player')),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            ),
          )
        : await showModalBottomSheet<bool>(
            context: context,
            builder: (c) => SafeArea(
              child: ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Close player'),
                onTap: () => Navigator.pop(c, true),
              ),
            ),
          );
    if (close == true) await ref.read(playerProvider.notifier).stop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final playback = ref.watch(playerProvider);
    final controller = ref.read(playerProvider.notifier);
    final surah = widget.surah;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final card = Container(
      height: MiniBar.height,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: dark ? p.sunken : p.surface,
        shape: StadiumBorder(side: BorderSide(color: p.line, width: 0.5)),
        // The app's single elevation: floating chrome over content.
        shadows: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.4 : 0.10), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      // While the surah plays, the background scene moves behind the bar and
      // the bar takes its colours.
      child: SceneThemed(
        on: playback.playing,
        child: Builder(builder: (context) {
          final t = Theme.of(context).textTheme;
          return Stack(
            children: [
              Positioned.fill(child: SceneLayer(on: playback.playing, wash: (look) => look.barWash)),
              Padding(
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
                          playback.error != null
                              ? Text('Couldn’t play this surah', maxLines: 1, style: t.bodySmall!.copyWith(color: Theme.of(context).colorScheme.error))
                              : Text('Surah ${surah.number}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                        ],
                      ),
                    ),
                    PlayPauseButton(playing: playback.playing, loading: playback.loading, onTap: controller.toggle, size: 44, filled: false),
                    BarButton(
                      icon: Icons.skip_next_rounded,
                      size: 28,
                      tooltip: 'Next surah',
                      onTap: surah.number < 114 ? () => controller.skip(1) : null,
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      // A compact pill, inset from the sides by a share of the screen width
      // (64 pt on a large phone), never wider than a phone-sized bar.
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: MiniBar.inset(MediaQuery.sizeOf(context).width)),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: MiniBar.maxWidth),
            child: AnimatedBuilder(
              animation: _dy,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _dy.value),
                child: Opacity(opacity: (1 - (_dy.value / 160)).clamp(0.0, 1.0), child: child),
              ),
              child: Semantics(
                button: true,
                label: 'Open ${surah.english}',
                customSemanticsActions: {const CustomSemanticsAction(label: 'Close player'): controller.stop},
                child: GestureDetector(
                  onTap: () => widget.onOpen(surah),
                  onLongPress: _menu,
                  onVerticalDragStart: (_) => _dy.stop(),
                  onVerticalDragUpdate: _onDragUpdate,
                  onVerticalDragEnd: _onDragEnd,
                  child: card,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The surah's name in a circle, ringed by how far it has played: the ring
/// starts at the top and fills clockwise, like the border on Home's card.
class ProgressGlyph extends ConsumerWidget {
  const ProgressGlyph({super.key, required this.glyph});

  final String glyph;

  static const _size = 48.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final total = ref.watch(playerProvider.select((s) => s.duration));
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: _size - 8,
            height: _size - 8,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(glyph, textDirection: TextDirection.ltr, style: glyphStyle(20, p.accent)),
            ),
          ),
          Positioned.fill(
            child: LivePosition(
              builder: (context, pos) {
                final frac = total.inMilliseconds == 0 ? 0.0 : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
                return CustomPaint(painter: _RingPainter(frac, track: p.line, fill: p.accent));
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.frac, {required this.track, required this.fill});

  final double frac;
  final Color track;
  final Color fill;

  static const _stroke = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, paint..color = track);
    if (frac > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * frac, false, paint..color = fill);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.frac != frac || old.track != track || old.fill != fill;
}
