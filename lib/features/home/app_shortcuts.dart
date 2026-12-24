import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings.dart';
import '../../widgets/chrome.dart';
import '../insights/insights_screen.dart';
import '../settings/legal_screens.dart';
import '../settings/settings_screen.dart';

/// Things in the app (pages and settings) that the home search can also find.
/// The search hint doesn't mention them; they're a quiet shortcut.
enum AppShortcut {
  settings(['settings', 'preferences', 'options', 'setup']),
  insights(['insights', 'stats', 'statistics', 'streak', 'listening time', 'history', 'progress']),
  theme(['theme', 'appearance', 'dark mode', 'light mode', 'dark', 'light', 'night mode']),
  textSize(['urdu text size', 'text size', 'font size', 'font', 'size', 'bigger text', 'smaller text', 'zoom']),
  autoplay(['play next surah', 'next surah', 'autoplay', 'auto play', 'auto-play', 'continue playing']),
  about(['about', 'credits', 'elevenlabs', 'eleven labs', 'shamshad', 'reciter', 'quran.net', 'audio source']),
  privacy(['privacy policy', 'privacy', 'data', 'tracking']),
  terms(['terms & conditions', 'terms and conditions', 'terms', 'conditions']),
  licences(['open-source licences', 'open source licenses', 'licences', 'licenses', 'license', 'licence', 'open source']),
  version(['version', 'app version', 'build']);

  const AppShortcut(this.keywords);

  final List<String> keywords;
}

List<AppShortcut> shortcutsMatching(String query) {
  final q = query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (q.length < 3) return const [];
  bool hit(String k) => k.startsWith(q) || k.contains(' $q') || (k.length >= 4 && q.contains(k));
  return [for (final s in AppShortcut.values) if (s.keywords.any(hit)) s];
}

/// The matched shortcuts as one grouped list. Settings act right here (switch,
/// theme); pages open with a push, so Back returns to the search.
class ShortcutResults extends ConsumerWidget {
  const ShortcutResults({super.key, required this.items, this.onLeave});

  final List<AppShortcut> items;

  /// Called before a page is pushed (e.g. to drop the keyboard).
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final version = ref.watch(appVersionProvider).value ?? '';
    void push(Widget page) {
      onLeave?.call();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    Widget row(AppShortcut x) => switch (x) {
          AppShortcut.settings => GroupRow(icon: CupertinoIcons.gear_alt, title: 'Settings', onTap: () => push(const SettingsScreen())),
          AppShortcut.insights => GroupRow(icon: CupertinoIcons.chart_bar_alt_fill, title: 'Insights', subtitle: 'Your listening time and streaks', onTap: () => push(const InsightsScreen())),
          AppShortcut.theme => Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconTile(Icons.contrast_rounded),
                      const SizedBox(width: 12),
                      Text('Theme', style: Theme.of(context).textTheme.bodyLarge),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppSegmented<ThemeMode>(
                    value: s.themeMode,
                    options: const {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'},
                    onChanged: c.setThemeMode,
                  ),
                ],
              ),
            ),
          AppShortcut.textSize => GroupRow(icon: Icons.text_fields_rounded, title: 'Urdu text size', value: '${s.urduSize.round()} pt', onTap: () => push(const TextSizeScreen())),
          AppShortcut.autoplay => GroupRow(
              icon: s.autoplayNext ? Icons.playlist_play_rounded : Icons.stop_circle_outlined,
              title: 'Play next surah',
              onTap: () {
                HapticFeedback.selectionClick();
                c.setAutoplayNext(!s.autoplayNext);
              },
              trailing: AppSwitch(value: s.autoplayNext, onChanged: c.setAutoplayNext),
            ),
          AppShortcut.about => GroupRow(icon: Icons.info_outline_rounded, title: 'About this app', onTap: () => push(const AboutScreen())),
          AppShortcut.privacy => GroupRow(icon: Icons.lock_outline_rounded, title: 'Privacy policy', onTap: () => push(const PrivacyScreen())),
          AppShortcut.terms => GroupRow(icon: Icons.gavel_rounded, title: 'Terms & conditions', onTap: () => push(const TermsScreen())),
          AppShortcut.licences => GroupRow(
              icon: Icons.code_rounded,
              title: 'Open-source licences',
              onTap: () {
                onLeave?.call();
                showLicensePage(context: context, applicationName: 'Urdu Audio Quran', applicationVersion: version);
              },
            ),
          AppShortcut.version => GroupRow(icon: Icons.tag_rounded, title: 'Version', value: version),
        };

    return InsetGroup(children: [for (final x in items) row(x)]);
  }
}
