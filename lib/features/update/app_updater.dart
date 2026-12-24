import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update_flutter/in_app_update_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/app_sheet.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/common.dart';

/// In-app updates (package `in_app_update_flutter`).
///
/// * Android: Google Play's In-App Updates. A normal update downloads in the
///   background (flexible) and, once ready, the app's sheet offers "Restart now". An
///   update given priority 4–5 in Play Console uses the full-screen
///   (immediate) flow instead.
/// * iOS: if the App Store has a newer version, the app's own sheet offers it
///   and "Update" opens the App Store page inside the app.
///
/// Asks at most once a day. Every failure is silent: no internet, no Play
/// Store, a sideloaded/debug build or an app not yet on the store simply means
/// there is nothing to show.
///
/// A tapped "update" notification (`force`) skips the daily limit and the
/// asking: Android goes straight to Play's full-screen update, iOS straight
/// to the App Store page. If Play doesn't report the update yet (it can lag
/// a few hours behind a release) or can't be asked, its store page opens.
const _lastCheckKey = 'updateLastCheck.v1';

/// Play Console update priority (0–5) at or above which the update is immediate.
const _immediatePriority = 4;

final _plugin = InAppUpdateFlutter();
StreamSubscription<InstallStateAndroid>? _installSub;

Future<void> checkForAppUpdate(BuildContext context, SharedPreferences prefs, {bool force = false}) async {
  if (kDebugMode || kIsWeb) return; // store APIs only answer for store installs
  final now = DateTime.now();
  final last = DateTime.tryParse(prefs.getString(_lastCheckKey) ?? '');
  if (!force && last != null && now.difference(last) < const Duration(hours: 20)) return;
  await prefs.setString(_lastCheckKey, now.toIso8601String());
  try {
    if (Platform.isAndroid) {
      if (context.mounted) await (force ? _androidNow() : _android(context));
    } else if (Platform.isIOS) {
      if (context.mounted) await (force ? _iosNow() : _ios(context));
    }
  } on Object catch (e) {
    debugPrint('Update check skipped: $e');
    if (force && Platform.isAndroid) await _openPlayStore();
  }
}

/// From an "update" notification: Play's full-screen update when it allows
/// one, else the store page.
Future<void> _androidNow() async {
  final info = await _plugin.checkUpdateAndroid();
  if (info.updateAvailability == UpdateAvailabilityAndroid.updateAvailable && info.isImmediateUpdateAllowed) {
    await _plugin.startImmediateUpdateAndroid();
    return;
  }
  if (info.installStatus == InstallStatusAndroid.downloaded) {
    await _plugin.completeUpdateAndroid();
    return;
  }
  await _openPlayStore();
}

Future<void> _iosNow() async {
  final info = await _plugin.checkUpdateIos();
  if (info.updateAvailability != UpdateAvailabilityIos.updateAvailable) return;
  await _plugin.showUpdateForIos(appStoreId: info.appStoreId);
}

/// The Play Store app's page for this app, or the web page without it.
Future<void> _openPlayStore() async {
  try {
    final id = (await PackageInfo.fromPlatform()).packageName;
    for (final url in ['market://details?id=$id', 'https://play.google.com/store/apps/details?id=$id']) {
      try {
        if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) return;
      } on Object catch (_) {}
    }
  } on Object catch (e) {
    debugPrint('Could not open Play Store: $e');
  }
}

Future<void> _android(BuildContext context) async {
  final info = await _plugin.checkUpdateAndroid();
  if (info.updateAvailability != UpdateAvailabilityAndroid.updateAvailable) {
    // A flexible update downloaded earlier but never installed: offer it again.
    if (info.installStatus == InstallStatusAndroid.downloaded && context.mounted) _offerRestart(context);
    return;
  }
  if (info.updatePriority >= _immediatePriority && info.isImmediateUpdateAllowed) {
    await _plugin.startImmediateUpdateAndroid();
    return;
  }
  if (!info.isFlexibleUpdateAllowed) return;
  await _installSub?.cancel();
  _installSub = _plugin.installStateStreamAndroid.listen((state) {
    if (state.status == InstallStatusAndroid.downloaded && context.mounted) {
      _offerRestart(context);
      _installSub?.cancel();
      _installSub = null;
    }
  });
  await _plugin.startFlexibleUpdateAndroid();
}

/// The flexible update has finished downloading: the app's own sheet asks to
/// restart now. "Later" leaves it downloaded, and it is offered again at the
/// next daily check.
Future<void> _offerRestart(BuildContext context) async {
  final restart = await showAppSheet<bool>(
    context,
    builder: (c) => SheetBody(
      leading: const BrandLogo(size: 84, duration: Duration(milliseconds: 900)),
      title: 'Update ready',
      message: 'The new version of Urdu Audio Quran has downloaded. Restart the app to start using it. It only takes a moment.',
      primary: PillButton(label: 'Restart now', icon: Icons.refresh_rounded, onTap: () => Navigator.pop(c, true)),
      secondary: PillButton(label: 'Later', filled: false, onTap: () => Navigator.pop(c, false)),
    ),
  );
  if (restart == true) await _plugin.completeUpdateAndroid();
}

Future<void> _ios(BuildContext context) async {
  final info = await _plugin.checkUpdateIos();
  if (info.updateAvailability != UpdateAvailabilityIos.updateAvailable || !context.mounted) return;
  final update = await showAppSheet<bool>(
    context,
    builder: (c) => SheetBody(
      leading: const BrandLogo(size: 84, duration: Duration(milliseconds: 900)),
      title: 'Update available',
      message: 'Version ${info.storeVersion} of Urdu Audio Quran is ready, with fixes and improvements.',
      primary: PillButton(label: 'Update', onTap: () => Navigator.pop(c, true)),
      secondary: PillButton(label: 'Later', filled: false, onTap: () => Navigator.pop(c, false)),
    ),
  );
  if (update == true) await _plugin.showUpdateForIos(appStoreId: info.appStoreId);
}
