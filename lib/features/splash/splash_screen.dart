import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/brand_logo.dart';
import '../settings/settings_screen.dart' show appVersionProvider;

/// Continues the plain native splash: the logo puts itself together (the book
/// rises, the headphones settle around it), the name fades in beneath, and
/// after a short hold the app takes over.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    // Read from the installed app; usually ready within a frame or two. Until
    // it is (or if it never is), the spot simply stays empty.
    final version = ref.watch(appVersionProvider).value;
    return Scaffold(
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                text: 'Powered by ',
                children: [TextSpan(text: 'Sazen', style: TextStyle(color: p.inkMuted, fontWeight: FontWeight.w600))],
              ),
              style: t.labelSmall!.copyWith(color: p.inkFaint),
            ).animate().fadeIn(delay: 900.ms, duration: 350.ms),
            const SizedBox(height: 4),
            SizedBox(
              height: 20,
              child: Center(
                child: AnimatedOpacity(
                  opacity: version == null ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    version == null ? '' : 'Version $version',
                    style: t.labelSmall!.copyWith(color: p.inkFaint, fontFeatures: kTabular),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HandoffSlot(
              child: BrandLogo(
                key: LogoHandoff.splash,
                size: 196,
                onAssembled: () => Future.delayed(const Duration(milliseconds: 450), onDone),
              ),
            ),
            const SizedBox(height: 20),
            Text('اردو آڈیو قرآن', style: urduStyle(30, p.ink, height: 1.5), textDirection: TextDirection.rtl)
                .animate()
                .fadeIn(delay: 650.ms, duration: 350.ms, curve: kEaseOut)
                .slideY(begin: 0.15, delay: 650.ms, duration: 350.ms, curve: kEaseOut),
            const SizedBox(height: 4),
            Text('URDU AUDIO QURAN', style: t.labelSmall!.copyWith(color: p.inkMuted, letterSpacing: 3))
                .animate()
                .fadeIn(delay: 800.ms, duration: 350.ms),
          ],
        ),
      ),
    );
  }
}
