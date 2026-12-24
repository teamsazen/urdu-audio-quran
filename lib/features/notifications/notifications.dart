import 'dart:async';

import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/cloud/analytics.dart';
import '../../core/cloud/cloud.dart';
import '../../core/settings.dart';
import '../../core/theme/palette.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/common.dart';
import '../insights/insights_store.dart';

/// Whether the system lets this app post notifications; null until known.
final notificationsProvider = NotifierProvider<NotificationsController, AuthorizationStatus?>(NotificationsController.new);

class NotificationsController extends Notifier<AuthorizationStatus?> {
  static const _askedKey = 'notif.systemAsked';

  @override
  AuthorizationStatus? build() {
    unawaited(refresh());
    return null;
  }

  bool get granted => state == AuthorizationStatus.authorized || state == AuthorizationStatus.provisional;

  /// The system prompt has been shown (or tried) at least once.
  bool get asked => ref.read(prefsProvider).getBool(_askedKey) ?? false;

  Future<void> refresh() async {
    final s = await ref.read(cloudProvider).notificationStatus();
    if (s != null) state = s;
  }

  /// Asks the system. [source]: onboarding, settings or contextual.
  Future<bool> request(String source) async {
    await ref.read(prefsProvider).setBool(_askedKey, true);
    final s = await ref.read(cloudProvider).requestNotifications();
    if (s != null) state = s;
    analytics.notificationPermission(source: source, result: s?.name ?? 'unavailable');
    return granted;
  }

  /// Turning notifications on once the system has already answered (or off
  /// at any time) happens in the phone's own settings.
  Future<void> openSystemSettings() async {
    try {
      if (Platform.isAndroid) {
        await const MethodChannel('app/system_settings').invokeMethod<bool>('notifications');
      } else {
        // The app's page in Settings, where Notifications is the first row.
        await launchUrl(Uri.parse('app-settings:'));
      }
    } on Object {
      // Nothing to open: the switch simply stays as it is.
    }
  }
}

const _softAskedKey = 'notif.contextualAsked';

/// Mark that the onboarding offered notifications and the user chose "Not now".
Future<void> rememberNotificationsDeferred(WidgetRef ref) => ref.read(prefsProvider).setBool('notif.deferred', true);

/// The second, well-timed ask: once someone has listened on two different
/// days, they know what the app is for, so a reminder makes sense to them.
/// Shown at most once, and only if they said "Not now" at the start.
Future<void> maybeAskForNotificationsInContext(BuildContext context, WidgetRef ref) async {
  final prefs = ref.read(prefsProvider);
  if (!(prefs.getBool('notif.deferred') ?? false) || (prefs.getBool(_softAskedKey) ?? false)) return;
  if (ref.read(insightsProvider).activeDays < 2) return;
  final c = ref.read(notificationsProvider.notifier);
  await c.refresh();
  if (c.granted || !context.mounted) return;
  final sheet = showAppSheet<bool>(context, builder: (_) => const _ReminderSheet());
  await prefs.setBool(_softAskedKey, true);
  final allow = await sheet;
  if (allow != true) {
    analytics.notificationPermission(source: 'contextual', result: 'dismissed');
    return;
  }
  // If the system won't prompt again (denied before), its settings are the only way.
  if (ref.read(notificationsProvider) == AuthorizationStatus.denied && c.asked) {
    analytics.notificationPermission(source: 'contextual', result: 'opened_settings');
    await c.openSystemSettings();
  } else {
    await c.request('contextual');
  }
}

/// Bell in a soft accent circle, shared by onboarding and the reminder sheet.
class BellMark extends StatelessWidget {
  const BellMark({super.key, this.size = 92});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(Icons.notifications_active_rounded, size: size * 0.46, color: p.accent),
    );
  }
}

class _ReminderSheet extends StatelessWidget {
  const _ReminderSheet();

  @override
  Widget build(BuildContext context) => SheetBody(
    leading: const BellMark(),
    title: 'Keep listening, gently',
    message:
        'You have come back on more than one day. Want a quiet note now and then, '
        'like a correction to the text or something new in the app? Never more than needed.',
    primary: PillButton(label: 'Turn on notifications', onTap: () => Navigator.of(context).pop(true)),
    secondary: PillButton(label: 'Not now', filled: false, onTap: () => Navigator.of(context).pop(false)),
  );
}

/// "On", "Off", or a hint while the status is still unknown.
String notificationsLabel(AuthorizationStatus? s) => switch (s) {
  AuthorizationStatus.authorized || AuthorizationStatus.provisional => 'On',
  null => '',
  _ => 'Off',
};
