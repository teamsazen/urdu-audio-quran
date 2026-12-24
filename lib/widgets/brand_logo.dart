import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

const _book = AssetImage('assets/brand/logo_book.png');
const _headphones = AssetImage('assets/brand/logo_headphones.png');

/// Decodes both logo layers ahead of time, so the first frame of an
/// animation never shows a layer popping in late.
Future<void> precacheBrandLogo(BuildContext context) => Future.wait([
      precacheImage(_book, context),
      precacheImage(_headphones, context),
    ]);

/// The app's logo, built from its two layers: the open book, and the
/// headphones around it.
///
/// * [assemble]: on first show the book rises into place and the headphones
///   come down and settle on it, so the logo puts itself together.
/// * [idle]: every so often, the headphones give one very small settle (a
///   couple of pixels at header size). Off with Reduce Motion.
class BrandLogo extends StatefulWidget {
  const BrandLogo({
    super.key,
    required this.size,
    this.assemble = true,
    this.idle = false,
    this.duration = const Duration(milliseconds: 1100),
    this.delay = Duration.zero,
    this.onAssembled,
  });

  final double size;
  final bool assemble;
  final bool idle;
  final Duration duration;

  /// Wait before assembling (e.g. until the screen around it has settled).
  final Duration delay;
  final VoidCallback? onAssembled;

  @override
  State<BrandLogo> createState() => _BrandLogoState();
}

class _BrandLogoState extends State<BrandLogo> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: widget.duration, value: widget.assemble ? 0 : 1);
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  Timer? _timer;
  bool _started = false;

  static const _idleEvery = Duration(seconds: 9);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    precacheBrandLogo(context).timeout(const Duration(seconds: 2), onTimeout: () => [null, null]).whenComplete(() {
      if (!mounted) return;
      Future.delayed(widget.delay, () {
        if (!mounted) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          // Reduce Motion: a plain fade, no movement.
          _in.duration = const Duration(milliseconds: 300);
        }
        _in.forward().whenComplete(() {
          widget.onAssembled?.call();
          _scheduleIdle();
        });
      });
    });
  }

  void _scheduleIdle() {
    if (!widget.idle || !mounted) return;
    _timer?.cancel();
    _timer = Timer.periodic(_idleEvery, (_) {
      if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
      _idle.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _in.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      image: true,
      label: 'Urdu Audio Quran',
      child: SizedBox.square(
        dimension: s,
        child: AnimatedBuilder(
          animation: Listenable.merge([_in, _idle]),
          builder: (context, _) {
            final v = _in.value;
            // Book: fades in and rises over the first half.
            final b = kEaseOut.transform((v / 0.5).clamp(0.0, 1.0));
            // Headphones: come down and settle over the second part.
            final h = kEaseOut.transform(((v - 0.35) / 0.65).clamp(0.0, 1.0));
            // Idle: one soft dip of the headphones and back (a sine bump).
            final dip = math.sin(_idle.value * math.pi);
            final bookY = still ? 0.0 : (1 - b) * 0.05 * s;
            final phonesY = still ? 0.0 : (1 - h) * -0.08 * s + dip * 0.012 * s;
            final phonesScale = still ? 1.0 : 1.04 - 0.04 * h;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Headphones sit behind the book; the book covers their inner cushions.
                Opacity(
                  opacity: h,
                  child: Transform.translate(
                    offset: Offset(0, phonesY),
                    child: Transform.scale(scale: phonesScale, child: const Image(image: _headphones, filterQuality: FilterQuality.medium)),
                  ),
                ),
                Opacity(
                  opacity: b,
                  child: Transform.translate(
                    // The layers were drawn separately: at 90% and a touch higher
                    // the book sits between the ear cups exactly as in the icon.
                    offset: Offset(0, bookY - 0.012 * s),
                    child: Transform.scale(scale: 0.9, child: const Image(image: _book, filterQuality: FilterQuality.medium)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Hands the splash logo over to the home bar: the one logo flies from the
/// middle of the splash into its place in the bar, instead of one logo fading
/// out while another assembles.
abstract final class LogoHandoff {
  static final splash = GlobalKey(debugLabel: 'splash-logo');
  static final home = GlobalKey(debugLabel: 'home-logo');
  static final onboarding = GlobalKey(debugLabel: 'onboarding-logo');

  /// While true, both resting logos are hidden and only the flying one shows.
  static final flying = ValueNotifier<bool>(false);

  /// The logo arrived by flight, so the home one shows already put together.
  static bool landed = false;

  /// Where [key]'s logo sits on screen, or null if it isn't laid out.
  static Rect? rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

/// A resting logo that steps aside while its double is in flight.
class HandoffSlot extends StatelessWidget {
  const HandoffSlot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: LogoHandoff.flying,
        builder: (context, flying, child) => Opacity(opacity: flying ? 0 : 1, child: child),
        child: child,
      );
}
