import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud/analytics.dart';

/// Overridden in main() with the loaded instance.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.urduSize = 26,
    this.autoplayNext = true,
    this.onlineSync = false,
  });

  final ThemeMode themeMode;

  /// Font size of the transcript in the reader.
  final double urduSize;
  final bool autoplayNext;

  /// Back up the listening insights online once a day. Off by default.
  final bool onlineSync;

  AppSettings copyWith({ThemeMode? themeMode, double? urduSize, bool? autoplayNext, bool? onlineSync}) => AppSettings(
        themeMode: themeMode ?? this.themeMode,
        urduSize: urduSize ?? this.urduSize,
        autoplayNext: autoplayNext ?? this.autoplayNext,
        onlineSync: onlineSync ?? this.onlineSync,
      );
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  SharedPreferences get _p => ref.read(prefsProvider);

  @override
  AppSettings build() {
    final p = ref.read(prefsProvider);
    return AppSettings(
      themeMode: ThemeMode.values[p.getInt('themeMode') ?? ThemeMode.system.index],
      urduSize: p.getDouble('urduSize') ?? 26,
      autoplayNext: p.getBool('autoplayNext') ?? true,
      onlineSync: p.getBool('onlineSync') ?? false,
    );
  }

  void setThemeMode(ThemeMode m) {
    if (m == state.themeMode) return;
    state = state.copyWith(themeMode: m);
    _p.setInt('themeMode', m.index);
    analytics.settingChange('theme', m.name);
  }

  void setUrduSize(double v) {
    if (v == state.urduSize) return;
    state = state.copyWith(urduSize: v);
    _p.setDouble('urduSize', v);
    analytics.settingChange('text_size', v.round());
  }

  void setAutoplayNext(bool v) {
    if (v == state.autoplayNext) return;
    state = state.copyWith(autoplayNext: v);
    _p.setBool('autoplayNext', v);
    analytics.settingChange('autoplay_next', v);
  }

  void setOnlineSync(bool v) {
    if (v == state.onlineSync) return;
    state = state.copyWith(onlineSync: v);
    _p.setBool('onlineSync', v);
    analytics.onlineSync(v);
  }
}
