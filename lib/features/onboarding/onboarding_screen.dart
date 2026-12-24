import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cloud/analytics.dart';
import '../../core/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/chrome.dart';
import '../../widgets/common.dart';
import '../notifications/notifications.dart';

const _doneKey = 'onboarded.v1';

/// First launch only. Installs from before onboarding existed (they have
/// already seen the first-launch note) never see it.
bool needsOnboarding(WidgetRef ref) {
  final p = ref.read(prefsProvider);
  return !(p.getBool(_doneKey) ?? false) && !(p.getBool('firstNoteSeen.v1') ?? false);
}

/// Two short steps: make the app yours (theme and next surah, all on one
/// page, each already on its usual default), then an honest notifications ask.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    analytics.onboardingStart();
    analytics.screen('onboarding_preferences');
  }

  void _next() {
    HapticFeedback.selectionClick();
    analytics.onboardingStep('notifications');
    analytics.screen('onboarding_notifications');
    setState(() => _step = 1);
  }

  Future<void> _finish({required bool allow}) async {
    if (_busy) return;
    setState(() => _busy = true);
    var granted = false;
    if (allow) {
      granted = await ref.read(notificationsProvider.notifier).request('onboarding');
    } else {
      analytics.notificationPermission(source: 'onboarding', result: 'not_now');
      await rememberNotificationsDeferred(ref);
    }
    final s = ref.read(settingsProvider);
    analytics.onboardingComplete(theme: s.themeMode.name, autoplayNext: s.autoplayNext, notifications: granted);
    await ref.read(prefsProvider).setBool(_doneKey, true);
    // The "first note" is part of the first run too; it follows on Home.
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.paddingOf(context);
    return PopScope(
      // Back on the second step returns to the first.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: Scaffold(
        body: Padding(
          padding: EdgeInsets.only(top: media.top, bottom: media.bottom),
          child: Column(
            children: [
              _TopBar(step: _step, onBack: () => setState(() => _step = 0)),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  switchInCurve: kEaseOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, a) {
                    // Forward: the new step comes in from the right, the old one
                    // leaves to the left; going back mirrors it.
                    final incoming = child.key == ValueKey(_step);
                    final from = incoming == (_step == 1) ? 0.08 : -0.08;
                    return FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    );
                  },
                  child: _step == 0
                      ? _PreferencesStep(key: const ValueKey(0), onContinue: _next)
                      : _NotificationsStep(
                          key: const ValueKey(1),
                          busy: _busy,
                          onAllow: () => _finish(allow: true),
                          onLater: () => _finish(allow: false),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.step, required this.onBack});

  final int step;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 4,
            child: AnimatedOpacity(
              opacity: step == 1 ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: step != 1,
                child: BarButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: 'Back', onTap: onBack),
              ),
            ),
          ),
          // Two dots; the current one stretches into a short pill.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 2; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: kEaseOut,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == step ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(color: i == step ? p.accent : p.line, borderRadius: BorderRadius.circular(4)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreferencesStep extends ConsumerWidget {
  const _PreferencesStep({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final p = context.palette;
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    const header = EdgeInsets.fromLTRB(kGutter + 4, 18, kGutter + 4, 8);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                // The splash logo flies into this spot.
                Center(
                  child: HandoffSlot(child: BrandLogo(key: LogoHandoff.onboarding, size: 84, assemble: false)),
                ),
                const SizedBox(height: 14),
                Text('Make it yours', style: t.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kGutter + 12),
                  child: Text(
                    'Choose how the app looks and plays. Everything here can be changed later in Settings.',
                    style: t.bodyMedium!.copyWith(color: p.inkMuted),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SectionHeader('Appearance', padding: header),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kGutter),
                  child: AppSegmented<ThemeMode>(
                    value: s.themeMode,
                    options: const {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'},
                    onChanged: c.setThemeMode,
                  ),
                ),
                const SizedBox(height: 18),
                InsetGroup(
                  children: [
                    GroupRow(
                      icon: s.autoplayNext ? Icons.playlist_play_rounded : Icons.stop_circle_outlined,
                      title: 'Play next surah',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        c.setAutoplayNext(!s.autoplayNext);
                      },
                      trailing: AppSwitch(value: s.autoplayNext, onChanged: c.setAutoplayNext),
                    ),
                  ],
                ),
                Swap(
                  value: s.autoplayNext,
                  alignment: Alignment.centerLeft,
                  child: SectionFooter(
                    s.autoplayNext ? 'When a surah ends, the one after it starts on its own.' : 'Playback stops when a surah ends.',
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
          child: SizedBox(
            width: double.infinity,
            child: PillButton(label: 'Continue', onTap: onContinue),
          ),
        ),
      ],
    );
  }
}

class _NotificationsStep extends StatelessWidget {
  const _NotificationsStep({super.key, required this.busy, required this.onAllow, required this.onLater});

  final bool busy;
  final VoidCallback onAllow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.palette;
    final still = MediaQuery.disableAnimationsOf(context);
    Widget bell = const BellMark(size: 112);
    if (!still) {
      // Settles in, then one small ring.
      bell = bell
          .animate()
          .scale(begin: const Offset(0.86, 0.86), duration: 420.ms, curve: Curves.easeOutBack)
          .fadeIn(duration: 260.ms)
          .then(delay: 180.ms)
          .shake(hz: 3, rotation: 0.06, duration: 520.ms);
    }
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: kGutter + 12),
              child: Column(
                children: [
                  bell,
                  const SizedBox(height: 28),
                  Text('Stay gently reminded', style: t.headlineSmall, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    'Now and then we may send a short note: a correction to the text, or something new in the app. '
                    'Never more than needed, and you can turn them off any time.',
                    style: t.bodyMedium!.copyWith(color: p.inkMuted, height: 1.45),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 4),
          child: SizedBox(
            width: double.infinity,
            child: PillButton(label: 'Allow notifications', onTap: busy ? null : onAllow),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 4, kGutter, 12),
          child: SizedBox(
            width: double.infinity,
            child: PillButton(label: 'Not now', filled: false, onTap: busy ? null : onLater),
          ),
        ),
      ],
    );
  }
}
