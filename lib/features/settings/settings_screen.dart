import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/cloud/cloud.dart';
import '../../core/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/chrome.dart';
import '../../widgets/common.dart';
import '../home/first_launch_note.dart' show reportMistake;
import '../insights/insights_screen.dart';
import '../notifications/notifications.dart';
import 'legal_screens.dart';
import 'other_apps.dart';

/// Version and build number from the installed app itself, so Settings always
/// shows what is really on the phone ("1.0.0 (1)").
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.buildNumber.isEmpty ? info.version : '${info.version} (${info.buildNumber})';
});
const _sample = 'شروع اللہ کے نام سے جو بڑا مہربان نہایت رحم والا ہے۔';

/// Settings in the iOS inset-grouped pattern.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(settings: const RouteSettings(name: 'settings'), builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);
    final version = ref.watch(appVersionProvider).value ?? '';
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute(settings: RouteSettings(name: _screenName(page)), builder: (_) => page));

    return LargeTitlePage(
      title: 'Settings',
      showBack: true,
      slivers: [
        SliverList.list(
          children: [
            const SectionHeader('Appearance', padding: EdgeInsets.fromLTRB(kGutter + 4, 8, kGutter + 4, 8)),
            InsetGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: AppSegmented<ThemeMode>(
                    value: s.themeMode,
                    options: const {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'},
                    onChanged: c.setThemeMode,
                  ),
                ),
              ],
            ),
            const SectionHeader('Listening & reading'),
            InsetGroup(
              children: [
                GroupRow(icon: Icons.text_fields_rounded, title: 'Urdu text size', value: '${s.urduSize.round()} pt', onTap: () => push(const TextSizeScreen())),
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
            const SectionHeader('Notifications'),
            const InsetGroup(children: [_NotificationsRow()]),
            const SectionFooter('Only now and then: a correction to the text, or something new in the app.'),
            const SectionHeader('Insights'),
            InsetGroup(
              children: [
                GroupRow(icon: Icons.insights_rounded, title: 'Listening insights', onTap: () => push(const InsightsScreen())),
                const _OnlineSyncRow(),
                GroupRow(
                  icon: Icons.restart_alt_rounded,
                  title: 'Reset insights',
                  destructive: true,
                  chevron: false,
                  onTap: () => confirmResetInsights(context, ref),
                ),
              ],
            ),
            Swap(
              value: s.onlineSync,
              alignment: Alignment.centerLeft,
              child: SectionFooter(
                s.onlineSync
                    ? 'A copy of your listening history is backed up once a day, when the app opens.'
                    : 'Your listening history stays on this phone. Nothing is uploaded.',
              ),
            ),
            const SectionHeader('From Sazen'),
            InsetGroup(
              children: [
                GroupRow(
                  icon: Icons.language_rounded,
                  title: 'Our website',
                  value: 'teamsazen.com',
                  chevron: false,
                  trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.inkFaint),
                  onTap: () => openExternal(context, sazenWebsite),
                ),
                GroupRow(icon: Icons.apps_rounded, title: 'Our other apps', onTap: () => showOtherAppsSheet(context)),
              ],
            ),
            const SectionHeader('About'),
            InsetGroup(
              children: [
                GroupRow(icon: Icons.info_outline_rounded, title: 'About this app', onTap: () => push(const AboutScreen())),
                GroupRow(
                  icon: Icons.mail_outline_rounded,
                  title: 'Report a mistake',
                  subtitle: 'In the text or the audio',
                  chevron: false,
                  onTap: reportMistake,
                ),
                GroupRow(icon: Icons.lock_outline_rounded, title: 'Privacy policy', onTap: () => push(const PrivacyScreen())),
                GroupRow(icon: Icons.gavel_rounded, title: 'Terms & conditions', onTap: () => push(const TermsScreen())),
                GroupRow(
                  icon: Icons.code_rounded,
                  title: 'Open-source licences',
                  onTap: () => showLicensePage(context: context, applicationName: 'Urdu Audio Quran', applicationVersion: version),
                ),
              ],
            ),
            const SizedBox(height: 12),
            InsetGroup(children: [GroupRow(title: 'Version', value: version)]),
            const SizedBox(height: 32),
          ],
        ),
      ],
    );
  }
}

/// The switch shows what the system allows. The first time on, it asks; after
/// that (and to turn them off) it opens the phone's notification settings,
/// and the row catches up when the app comes back.
class _NotificationsRow extends ConsumerStatefulWidget {
  const _NotificationsRow();

  @override
  ConsumerState<_NotificationsRow> createState() => _NotificationsRowState();
}

class _NotificationsRowState extends ConsumerState<_NotificationsRow> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () => ref.read(notificationsProvider.notifier).refresh());
    ref.read(notificationsProvider.notifier).refresh();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _change(bool on) async {
    final c = ref.read(notificationsProvider.notifier);
    if (on && !c.asked) {
      await c.request('settings');
    } else {
      await c.openSystemSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(notificationsProvider);
    final on = ref.read(notificationsProvider.notifier).granted;
    return GroupRow(
      icon: on ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
      title: 'Notifications',
      onTap: status == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              _change(!on);
            },
      trailing: AppSwitch(value: on, onChanged: status == null ? (_) {} : _change),
    );
  }
}

/// Off by default. Turning it on backs up at once; after that, once a day.
class _OnlineSyncRow extends ConsumerWidget {
  const _OnlineSyncRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider.select((s) => s.onlineSync));
    final last = ref.watch(lastSyncedProvider);
    void change(bool v) {
      ref.read(settingsProvider.notifier).setOnlineSync(v);
      if (v) ref.read(cloudProvider).syncInsights(trigger: 'toggle');
    }

    return GroupRow(
      icon: on ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
      title: 'Online sync',
      subtitle: !on ? 'Back up insights once a day' : (last == null ? 'Not synced yet' : 'Last synced ${formatLastSynced(last)}'),
      onTap: () {
        HapticFeedback.selectionClick();
        change(!on);
      },
      trailing: AppSwitch(value: on, onChanged: change),
    );
  }
}

/// 'TextSizeScreen' → 'text_size', for analytics screen views.
String _screenName(Widget page) => page.runtimeType
    .toString()
    .replaceAll('Screen', '')
    .replaceAllMapped(RegExp('(?<=[a-z])([A-Z])'), (m) => '_${m[1]}')
    .toLowerCase();

String themeLabel(ThemeMode m) => switch (m) {
      ThemeMode.system => 'System',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

class TextSizeScreen extends ConsumerWidget {
  const TextSizeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(settingsProvider.select((s) => s.urduSize));
    return LargeTitlePage(
      title: 'Urdu text size',
      showBack: true,
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 8),
            TextSizeControl(size: size, onChanged: ref.read(settingsProvider.notifier).setUrduSize),
          ],
        ),
      ],
    );
  }
}

/// Live preview of the Urdu text above an A–A slider. Shared with the reader's sheet.
class TextSizeControl extends StatelessWidget {
  const TextSizeControl({super.key, required this.size, required this.onChanged, this.onChangeEnd});

  final double size;
  final ValueChanged<double> onChanged;

  /// Called once the finger lifts, for callers that apply the size only then.
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return InsetGroup(
      dividerIndent: 0,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 8),
          child: SizedBox(
            width: double.infinity,
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              curve: kEaseOut,
              style: urduStyle(size, p.ink, height: 2.0),
              child: const Text(_sample, textDirection: TextDirection.rtl),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 4, kGutter, 4),
          child: Row(
            children: [
              Text('A', style: t.bodySmall!.copyWith(color: p.ink)),
              Expanded(
                child: Slider(
                  value: size,
                  min: 20,
                  max: 38,
                  divisions: 9,
                  semanticFormatterCallback: (v) => '${v.round()} point',
                  onChanged: (v) {
                    if (v != size) HapticFeedback.selectionClick();
                    onChanged(v);
                  },
                  onChangeEnd: onChangeEnd,
                ),
              ),
              Text('A', style: t.titleLarge),
            ],
          ),
        ),
      ],
    );
  }
}
