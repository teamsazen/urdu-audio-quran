import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../core/cloud/analytics.dart';
import '../../core/settings.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../insights/insights_store.dart';

@immutable
class PlaybackState {
  const PlaybackState({this.surah, this.playing = false, this.loading = false, this.duration = Duration.zero, this.error});

  /// The surah loaded in the player (playing or paused), if any.
  final Surah? surah;
  final bool playing;
  final bool loading;
  final Duration duration;
  final String? error;

  PlaybackState copyWith({Surah? surah, bool? playing, bool? loading, Duration? duration, String? error, bool clearError = false}) =>
      PlaybackState(
        surah: surah ?? this.surah,
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        duration: duration ?? this.duration,
        error: clearError ? null : error ?? this.error,
      );
}

final playerProvider = NotifierProvider<PlayerController, PlaybackState>(PlayerController.new);

/// Owns the single [AudioPlayer]. Surahs are loaded one at a time: just_audio copies
/// a bundled asset to a cache file when it is loaded, so a 114-item playlist would
/// copy all 250 MB of audio up front.
class PlayerController extends Notifier<PlaybackState> {
  final AudioPlayer player = AudioPlayer();
  final _subs = <StreamSubscription<dynamic>>[];
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);
  bool _advancing = false;

  /// Counts listening time for Insights, once a second while audio plays.
  Timer? _ticker;

  @override
  PlaybackState build() {
    _subs
      ..add(player.playerStateStream.listen(_onPlayerState))
      ..add(player.durationStream.listen((d) {
        if (d != null) state = state.copyWith(duration: d);
      }))
      ..add(player.positionStream.listen(_maybeSave));
    ref.onDispose(() {
      _ticker?.cancel();
      for (final s in _subs) {
        s.cancel();
      }
      player.dispose();
    });
    unawaited(_init());
    return const PlaybackState();
  }

  /// Position updates frequent enough for word-by-word highlighting.
  /// Silent while a new surah loads: until then the player still reports where
  /// the previous one was, which would land the reader on the wrong line.
  Stream<Duration> get finePosition => player
      .createPositionStream(steps: 2000, minPeriod: const Duration(milliseconds: 40), maxPeriod: const Duration(milliseconds: 120))
      .where((_) => _loadingFrom == null);

  /// Where a surah being loaded will start, so callers never see the old one's position.
  Duration? _loadingFrom;

  Duration get position => _loadingFrom ?? player.position;

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    // Restore the last session, paused, so "continue listening" is one tap away.
    final prefs = ref.read(prefsProvider);
    final last = prefs.getInt('lastSurah');
    if (last == null) return;
    final surahs = await ref.read(surahsProvider.future);
    final s = surahs.firstWhere((x) => x.number == last, orElse: () => surahs.first);
    await _load(s, Duration(milliseconds: prefs.getInt('lastPositionMs') ?? 0));
  }

  /// On Android the audio comes from the install-time asset pack, which lands in
  /// the APK's own assets. ExoPlayer reads `file:///android_asset/` straight from
  /// there. (Not `asset:///`: just_audio treats that as a Flutter asset and
  /// fails, since the audio isn't bundled as one on Android.)
  static AudioSource _source(Surah s, {required MediaItem tag}) => Platform.isAndroid
      ? AudioSource.uri(Uri.parse('file:///android_asset/${s.audioAsset}'), tag: tag)
      : AudioSource.asset(s.audioAsset, tag: tag);

  Future<bool> _load(Surah s, Duration from) async {
    _loadingFrom = from;
    state = state.copyWith(surah: s, loading: true, duration: s.duration, clearError: true);
    try {
      await player.setAudioSource(
        _source(
          s,
          tag: MediaItem(
            id: s.padded,
            title: s.english,
            album: 'Urdu Audio Quran',
            artist: 'Surah ${s.number} · ${s.urdu}',
            duration: s.duration,
          ),
        ),
        initialPosition: from,
      );
      _loadingFrom = null;
      state = state.copyWith(loading: false);
      return true;
    } on Object catch (e) {
      _loadingFrom = null;
      state = state.copyWith(loading: false, playing: false, error: 'Could not play ${s.english}: $e');
      return false;
    }
  }

  /// Plays [s] from [from] (or resumes if [s] is already loaded and no position is given).
  Future<void> play(Surah s, {Duration? from}) async {
    if (state.surah?.number != s.number || player.processingState == ProcessingState.idle) {
      if (!await _load(s, from ?? Duration.zero)) return;
      analytics.surahPlay(s.number, fromSecond: (from ?? Duration.zero).inSeconds);
      _save(force: true);
    } else if (from != null) {
      await player.seek(from);
    }
    if (player.processingState == ProcessingState.completed) await player.seek(Duration.zero);
    unawaited(player.play());
  }

  Future<void> toggle() async {
    final s = state.surah;
    if (s == null) return;
    analytics.playPause(s.number, playing: !player.playing, atSecond: player.position.inSeconds);
    if (player.playing) {
      await player.pause();
      _save(force: true);
    } else {
      await play(s);
    }
  }

  Future<void> seek(Duration d) => player.seek(d < Duration.zero ? Duration.zero : d);

  Future<void> seekBy(Duration delta) {
    final s = state.surah;
    if (s != null) analytics.seekJump(s.number, delta.inSeconds);
    final total = state.duration;
    var t = player.position + delta;
    if (t < Duration.zero) t = Duration.zero;
    if (total > Duration.zero && t > total) t = total - const Duration(milliseconds: 200);
    return player.seek(t);
  }

  /// Close the player: stop, unload, and forget the saved session.
  Future<void> stop() async {
    await player.stop();
    state = const PlaybackState();
    final prefs = ref.read(prefsProvider);
    await prefs.remove('lastSurah');
    await prefs.remove('lastPositionMs');
  }

  Future<void> skip(int offset) async {
    final cur = state.surah;
    final surahs = ref.read(surahsProvider).value;
    if (cur == null || surahs == null) return;
    final n = cur.number + offset;
    if (n < 1 || n > surahs.length) return;
    // A quick "previous" tap restarts the current surah, like every music app.
    if (offset < 0 && player.position > const Duration(seconds: 4)) {
      await player.seek(Duration.zero);
      return;
    }
    if (!_advancing) analytics.surahSkip(cur.number, to: n);
    await play(surahs[n - 1], from: Duration.zero);
  }

  void _onPlayerState(PlayerState ps) {
    final loading = ps.processingState == ProcessingState.loading || ps.processingState == ProcessingState.buffering;
    state = state.copyWith(playing: ps.playing && ps.processingState != ProcessingState.completed, loading: loading);
    _syncTicker();
    if (ps.processingState == ProcessingState.completed && !_advancing) {
      _advancing = true;
      _onCompleted().whenComplete(() => _advancing = false);
    }
  }

  void _syncTicker() {
    if (state.playing && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        final s = state.surah;
        if (s != null && player.playing && player.processingState == ProcessingState.ready) {
          ref.read(insightsProvider.notifier).tick(s.number);
        }
      });
    } else if (!state.playing && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
      ref.read(insightsProvider.notifier).flush();
    }
  }

  Future<void> _onCompleted() async {
    final cur = state.surah;
    if (cur == null) return;
    ref.read(insightsProvider.notifier).completed(cur.number);
    analytics.surahComplete(cur.number);
    if (ref.read(settingsProvider).autoplayNext && cur.number < 114) {
      analytics.autoplayNext(cur.number, cur.number + 1);
      await skip(1);
    } else {
      await player.pause();
      await player.seek(Duration.zero);
    }
  }

  void _maybeSave(Duration _) => _save();

  void _save({bool force = false}) {
    final s = state.surah;
    // Mid-load the player still holds the previous surah's position.
    if (s == null || _loadingFrom != null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSave) < const Duration(seconds: 5)) return;
    _lastSave = now;
    final prefs = ref.read(prefsProvider);
    prefs.setInt('lastSurah', s.number);
    prefs.setInt('lastPositionMs', player.position.inMilliseconds);
  }
}

/// Builds with the playback position, every frame while the surah plays, so
/// progress (the scrubber, the mini player's ring) glides instead of stepping
/// with the player's few updates a second. The player interpolates its
/// position between updates, so each frame reads the true spot. While paused
/// it rebuilds only when the position changes (a seek).
class LivePosition extends ConsumerStatefulWidget {
  const LivePosition({super.key, required this.builder});

  final Widget Function(BuildContext context, Duration position) builder;

  @override
  ConsumerState<LivePosition> createState() => _LivePositionState();
}

class _LivePositionState extends ConsumerState<LivePosition> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));
  StreamSubscription<Duration>? _seeks;

  @override
  void initState() {
    super.initState();
    final controller = ref.read(playerProvider.notifier);
    _seeks = controller.player.positionStream.listen((_) {
      if (!_ticker.isActive && mounted) setState(() {});
    });
    _sync(ref.read(playerProvider).playing);
  }

  void _sync(bool playing) {
    if (playing && !_ticker.isActive) {
      _ticker.start();
    } else if (!playing && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _seeks?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerProvider.select((s) => s.playing), (_, playing) => _sync(playing));
    return widget.builder(context, ref.read(playerProvider.notifier).position);
  }
}
