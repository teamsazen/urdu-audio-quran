import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/cloud/analytics.dart';
import '../../core/settings.dart';
import '../player/player_controller.dart';

/// A calm moving background behind the recitation: a silent looping video,
/// a poster shown while it loads (or when motion is reduced) and its own
/// looping sound. All of it is bundled, so a scene works offline.
enum Scene {
  off('off', 'Off', Icons.block_rounded),
  rain('rain', 'Rain', Icons.water_drop_rounded),
  birds('birds', 'Birds', Icons.eco_rounded);

  const Scene(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;

  static const _dir = 'assets/scenes';

  String get video => '$_dir/$id.mp4';
  String get poster => '$_dir/$id.jpg';
  String get sound => '$_dir/$id.m4a';

  static Scene fromId(String? id) => Scene.values.firstWhere((s) => s.id == id, orElse: () => Scene.rain);
}

@immutable
class SceneSettings {
  const SceneSettings({this.scene = Scene.rain, this.volume = defaultVolume});

  /// Soft enough to sit under the recitation.
  static const defaultVolume = 0.3;

  final Scene scene;

  /// Loudness of the scene's own sound, 0–1. 0 keeps the scene silent.
  final double volume;
}

final sceneSettingsProvider = NotifierProvider<SceneSettingsController, SceneSettings>(SceneSettingsController.new);

class SceneSettingsController extends Notifier<SceneSettings> {
  @override
  SceneSettings build() {
    final p = ref.read(prefsProvider);
    return SceneSettings(scene: Scene.fromId(p.getString('scene')), volume: (p.getDouble('sceneVolume') ?? SceneSettings.defaultVolume).clamp(0.0, 1.0));
  }

  void setScene(Scene s) {
    if (s == state.scene) return;
    state = SceneSettings(scene: s, volume: state.volume);
    ref.read(prefsProvider).setString('scene', s.id);
    analytics.settingChange('scene', s.id);
  }

  /// Live while dragging; [save] once the finger lifts.
  void setVolume(double v, {bool save = false}) {
    state = SceneSettings(scene: state.scene, volume: v.clamp(0.0, 1.0));
    if (save) {
      ref.read(prefsProvider).setDouble('sceneVolume', state.volume);
      analytics.settingChange('scene_volume', (state.volume * 100).round());
    }
  }
}

/// What the screens draw: the scene, and its video once it is ready.
@immutable
class SceneView {
  const SceneView(this.scene, [this.video]);

  final Scene scene;
  final VideoPlayerController? video;
}

/// Owns the one video and the one sound for the chosen scene, shared by every
/// place that shows it (reader, now-playing card, the playing row), so only
/// one video is ever decoded.
///
/// Both move only while the recitation plays: the video pauses with it (and
/// while the app is in the background), the sound pauses with it but keeps
/// going in the background alongside it.
final sceneProvider = NotifierProvider<SceneEngine, SceneView>(SceneEngine.new);

class SceneEngine extends Notifier<SceneView> {
  VideoPlayerController? _video;
  VideoPlayerController? _sound;
  int _generation = 0;
  bool _visible = true;

  /// Android: never take audio focus, or ExoPlayer would pause the recitation.
  /// iOS: keep the session as the recitation set it up (no mixing), so the
  /// lock screen controls stay the recitation's.
  static VideoPlayerOptions _options({required bool background}) => VideoPlayerOptions(mixWithOthers: Platform.isAndroid, allowBackgroundPlayback: background);

  @override
  SceneView build() {
    final life = AppLifecycleListener(
      onStateChange: (s) {
        _visible = s == AppLifecycleState.resumed;
        _sync();
      },
    );
    ref.listen(sceneSettingsProvider.select((s) => s.scene), (_, s) => _load(s));
    ref.listen(sceneSettingsProvider.select((s) => s.volume), (_, v) {
      _sound?.setVolume(v);
      _sync();
    });
    ref.listen(playerProvider.select((s) => s.playing), (_, _) => _sync());
    ref.onDispose(() {
      life.dispose();
      _generation++;
      _release(_video, _sound);
    });
    final scene = ref.read(sceneSettingsProvider).scene;
    scheduleMicrotask(() => _load(scene));
    return SceneView(scene);
  }

  Future<void> _load(Scene scene) async {
    final generation = ++_generation;
    final oldVideo = _video, oldSound = _sound;
    _video = null;
    _sound = null;
    state = SceneView(scene);
    _release(oldVideo, oldSound);
    if (scene == Scene.off) return;

    final video = VideoPlayerController.asset(scene.video, videoPlayerOptions: _options(background: false));
    final sound = VideoPlayerController.asset(scene.sound, videoPlayerOptions: _options(background: true));
    try {
      await Future.wait([video.initialize(), sound.initialize()]);
      await video.setVolume(0);
      await video.setLooping(true);
      await sound.setLooping(true);
      await sound.setVolume(ref.read(sceneSettingsProvider).volume);
    } on Object catch (e) {
      // The poster still shows; the scene just doesn't move.
      if (kDebugMode) debugPrint('[scene] ${scene.id} failed: $e');
      await video.dispose();
      await sound.dispose();
      return;
    }
    if (generation != _generation) {
      await video.dispose();
      await sound.dispose();
      return;
    }
    _video = video;
    _sound = sound;
    state = SceneView(scene, video);
    _sync();
  }

  /// Screens may still be drawing the old video for a frame or two (and
  /// fading it out), so let them go before it is freed.
  static void _release(VideoPlayerController? video, VideoPlayerController? sound) {
    sound?.dispose();
    if (video != null) Future.delayed(const Duration(milliseconds: 900), video.dispose);
  }

  void _sync() {
    final playing = ref.read(playerProvider).playing;
    final video = _video, sound = _sound;
    if (video != null) {
      if (playing && _visible) {
        video.play();
      } else {
        video.pause();
      }
    }
    if (sound != null) {
      if (playing && ref.read(sceneSettingsProvider).volume > 0) {
        sound.play();
      } else {
        sound.pause();
      }
    }
  }
}
