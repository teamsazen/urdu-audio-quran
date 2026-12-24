import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../data/models.dart';
// import '../../widgets/common.dart'; // formatDuration, for the hidden line start time.

/// One sentence of the translation, set as ordinary flowing Urdu text.
///
/// While its surah is playing the words are coloured by where the voice is:
/// not yet recited → faint, being recited → the theme's accent, already recited
/// → full ink. Nothing is boxed or padded, so the line keeps its natural spacing.
///
/// It listens to the global active-word index but rebuilds only when its own
/// state changes, so a 400-segment surah stays smooth.
class SegmentView extends StatefulWidget {
  const SegmentView({
    super.key,
    required this.segment,
    required this.activeWord,
    required this.tracking,
    required this.fontSize,
    required this.onWordTap,
    this.playing = false,
  });

  final Segment segment;
  final ValueNotifier<int> activeWord;

  /// This surah is loaded in the player, so words are dimmed and highlighted.
  final bool tracking;
  final double fontSize;
  final ValueChanged<Word> onWordTap;

  /// Audio is running, so the current word's colour sweeps across it.
  final bool playing;

  @override
  State<SegmentView> createState() => _SegmentViewState();
}

class _SegmentViewState extends State<SegmentView> with SingleTickerProviderStateMixin {
  /// -1: not reached yet. 0..n-1: that word is being recited. n: finished.
  late int _local = _compute();
  late List<TapGestureRecognizer> _taps = _makeTaps();

  /// Progress of the colour sweeping across the word being recited.
  late final AnimationController _wipe = AnimationController(vsync: this);
  final _topKey = GlobalKey();

  int _compute() {
    final s = widget.segment;
    final a = widget.activeWord.value;
    if (a < s.firstWord) return -1;
    if (a > s.lastWord) return s.words.length;
    return a - s.firstWord;
  }

  bool get _hasActiveWord => widget.tracking && _local >= 0 && _local < widget.segment.words.length;

  List<TapGestureRecognizer> _makeTaps() => [
        for (final w in widget.segment.words) TapGestureRecognizer()..onTap = () => widget.onWordTap(w),
      ];

  /// Starts the sweep for a newly active word, or keeps it in step with play/pause.
  void _syncWipe({required bool restart}) {
    if (!_hasActiveWord) {
      _wipe.stop();
      return;
    }
    final w = widget.segment.words[_local];
    _wipe.duration = Duration(milliseconds: ((w.end - w.start) * 1000).round().clamp(90, 1600));
    if (restart) _wipe.value = 0;
    if (widget.playing && _wipe.value < 1) {
      _wipe.forward();
    } else if (!widget.playing) {
      _wipe.stop();
    }
  }

  void _onActive() {
    final v = _compute();
    if (v != _local) {
      setState(() => _local = v);
      _syncWipe(restart: true);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.activeWord.addListener(_onActive);
    _syncWipe(restart: true);
  }

  @override
  void didUpdateWidget(SegmentView old) {
    super.didUpdateWidget(old);
    if (old.activeWord != widget.activeWord) {
      old.activeWord.removeListener(_onActive);
      widget.activeWord.addListener(_onActive);
    }
    if (old.segment != widget.segment) {
      for (final r in _taps) {
        r.dispose();
      }
      _taps = _makeTaps();
    }
    final prev = _local;
    _local = _compute();
    _syncWipe(restart: prev != _local);
  }

  @override
  void dispose() {
    widget.activeWord.removeListener(_onActive);
    _wipe.dispose();
    for (final r in _taps) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        // Changing the text size eases the words to their new size.
        tween: Tween(end: widget.fontSize),
        duration: const Duration(milliseconds: 220),
        curve: kEaseOut,
        builder: (context, size, _) => _build(context, size),
      );

  /// The words as plain text spans. Both layers use exactly these spans and
  /// only change colours, so the line is laid out once and never shifts.
  TextSpan _spans(TextStyle base, Color Function(int) colorOf, {bool taps = false}) {
    final words = widget.segment.words;
    return TextSpan(
      style: base,
      children: [
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0) const TextSpan(text: ' '),
          TextSpan(
            text: words[i].text,
            // The muqatta'at are set in the Quran face; colour still follows the voice.
            style: isMuqattaat(words[i].text) ? quranicStyle(base).copyWith(color: colorOf(i)) : TextStyle(color: colorOf(i)),
            recognizer: taps ? _taps[i] : null,
          ),
        ],
      ],
    );
  }

  /// UTF-16 range of word [i] inside the paragraph text.
  TextSelection _rangeOf(int i) {
    final words = widget.segment.words;
    var start = 0;
    for (var j = 0; j < i; j++) {
      start += words[j].text.length + 1;
    }
    return TextSelection(baseOffset: start, extentOffset: start + words[i].text.length);
  }

  Widget _build(BuildContext context, double fontSize) {
    final p = context.palette;
    // final s = widget.segment; // Needed again with the line start time below.
    final tracking = widget.tracking;
    final active = _hasActiveWord;
    final base = urduStyle(fontSize, p.ink, height: 2.0);

    // Bottom layer: recited words in ink, the rest (and the word being said) faint.
    Color colorOf(int i) {
      if (!tracking) return p.ink;
      return i < _local ? p.ink : p.inkFaint;
    }

    Widget text = Text.rich(_spans(base, colorOf, taps: true), textDirection: TextDirection.rtl, textAlign: TextAlign.start);

    if (active) {
      // Top layer: the same paragraph, transparent except the current word in
      // the accent. A mask sweeps across that word right to left, so the colour
      // flows over the text like a wave while the glyphs stay perfectly still.
      final top = Text.rich(
        _spans(base, (i) => i == _local ? p.accent : Colors.transparent),
        key: _topKey,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.start,
      );
      final still = MediaQuery.disableAnimationsOf(context);
      // Passthrough: the bottom paragraph gets the full width, exactly like the
      // top one, so short lines line up word for word (a loose fit let the
      // bottom shrink to its text and sit at the left while the top sat right).
      text = Stack(
        fit: StackFit.passthrough,
        children: [
          text,
          Positioned.fill(
            child: IgnorePointer(
              child: still
                  ? top
                  : AnimatedBuilder(
                      animation: _wipe,
                      builder: (context, child) => ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => _mask(rect, _wipe.value),
                        child: child,
                      ),
                      child: top,
                    ),
            ),
          ),
        ],
      );
    }

    // The line being recited sits on a soft accent card, so the eye can find
    // its place at a glance; the colour change is a quick cross-fade.
    // Only the highlight's strength animates; its colour follows the theme at
    // once, so a theme switch never shows the card fading on its own.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: active ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: kEaseOut,
      builder: (context, a, child) => Container(
        margin: const EdgeInsets.symmetric(horizontal: kGutter - 8, vertical: 2),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        decoration: BoxDecoration(color: p.accentSoft.withValues(alpha: a), borderRadius: BorderRadius.circular(kRadiusCard)),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Start time of each line (0:00, 0:09…), hidden for now. Uncomment to bring it back.
          // Text(
          //   formatDuration(Duration(milliseconds: (s.start * 1000).round())),
          //   style: Theme.of(context).textTheme.labelSmall!.copyWith(color: active ? p.accent : p.inkFaint, fontFeatures: kTabular),
          // ),
          text,
        ],
      ),
    );
  }

  /// Opaque to the right of the sweep's edge, clear to its left, with a soft
  /// feathered edge, in the paragraph's own coordinates.
  Shader _mask(Rect rect, double v) {
    const shown = [Colors.white, Colors.white];
    final para = _topKey.currentContext?.findRenderObject();
    if (para is! RenderParagraph || !para.hasSize || rect.width <= 0) {
      return const LinearGradient(colors: shown).createShader(rect);
    }
    final boxes = para.getBoxesForSelection(_rangeOf(_local));
    if (boxes.isEmpty) return const LinearGradient(colors: shown).createShader(rect);
    final box = boxes.first.toRect();
    // Lead with a little head start so the colour never trails the voice.
    final t = (Curves.easeOut.transform(v) * 1.15 + 0.12).clamp(0.0, 1.2);
    final edge = box.right - box.width * t;
    final feather = box.width * 0.18;
    double at(double x) => (x / rect.width).clamp(0.0, 1.0);
    return LinearGradient(
      colors: const [Colors.transparent, Colors.transparent, Colors.white, Colors.white],
      stops: [0, at(edge - feather), at(edge), 1],
    ).createShader(rect);
  }
}
