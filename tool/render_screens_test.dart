// Renders preview screenshots of the home and reader screens, light and dark,
// at iPhone 16 Pro size, without a simulator or device.
//
//   flutter test tool/render_screens_test.dart
//
// Writes PNGs to build/previews/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:urdu_audio_quran/core/settings.dart';
import 'package:urdu_audio_quran/core/theme/app_theme.dart';
import 'package:urdu_audio_quran/data/models.dart';
import 'package:urdu_audio_quran/data/repository.dart';
import 'package:urdu_audio_quran/features/home/home_screen.dart';
import 'package:urdu_audio_quran/features/insights/insights_screen.dart';
import 'package:urdu_audio_quran/features/insights/insights_store.dart';
import 'package:urdu_audio_quran/features/player/player_controller.dart';
import 'package:urdu_audio_quran/features/reader/reader_screen.dart';
import 'package:urdu_audio_quran/features/settings/legal_screens.dart';
import 'package:urdu_audio_quran/features/settings/settings_screen.dart';
import 'package:urdu_audio_quran/features/splash/splash_screen.dart';

import '../test/support/sample_transcript.dart';

late List<Surah> _surahs;

/// A player frozen at a moment: [surah] playing at [at].
class _FakePlayer extends PlayerController {
  _FakePlayer(this.at);

  final Duration at;

  @override
  PlaybackState build() => PlaybackState(surah: _surahs[66], playing: true, duration: _surahs[66].duration);

  @override
  Duration get position => at;

  @override
  Stream<Duration> get finePosition => const Stream.empty();
}

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    final sdk = Platform.environment['FLUTTER_ROOT']!;
    await _font('MaterialIcons', ['$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    final packages = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())['packages'] as List;
    final cupertino = Uri.parse(packages.firstWhere((p) => p['name'] == 'cupertino_icons')['rootUri'] as String).toFilePath();
    await _font('packages/cupertino_icons/CupertinoIcons', ['$cupertino/assets/CupertinoIcons.ttf']);
    await _font(latinFont, ['assets/fonts/GoogleSans-Regular.ttf']);
    await _font(urduFont, ['assets/fonts/JameelNooriNastaleeq.ttf']);
    await _font(surahGlyphFont, ['assets/fonts/SurahNameV2.ttf']);
    _surahs = [for (final j in jsonDecode(File('assets/data/surahs.json').readAsStringSync()) as List) Surah.fromJson(j as Map<String, dynamic>)];
  });

  Future<void> shot(WidgetTester tester, String name, Brightness b, Widget screen, {Map<String, Object> extraPrefs = const {}, bool scrollToEnd = false, Future<void> Function(WidgetTester)? act}) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'urduSize': 26.0, 'firstNoteSeen.v1': true, ...extraPrefs});
    final prefs = await SharedPreferences.getInstance();
    final file = File('assets/data/transcripts/067.json');
    final transcript = file.existsSync() ? Transcript.fromJson(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>) : sampleTranscript(67);
    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        surahsProvider.overrideWith((ref) async => _surahs),
        transcriptProvider(67).overrideWith((ref) async => transcript),
        playerProvider.overrideWith(() => _FakePlayer(const Duration(seconds: 57))),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(b), home: screen),
      ),
    ));
    // Real image decoding (the logo layers) happens outside fake time.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (scrollToEnd) {
      final pos = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      pos.jumpTo(pos.maxScrollExtent);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    if (act != null) await act(tester);
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final img = await boundary.toImage(pixelRatio: 3);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('build/previews/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  for (final b in Brightness.values) {
    final tag = b == Brightness.light ? 'light' : 'dark';
    testWidgets('home $tag', (t) => shot(t, 'home_$tag', b, const HomeScreen()));
    testWidgets('first note $tag', (t) => shot(t, 'note_$tag', b, const HomeScreen(), extraPrefs: {'firstNoteSeen.v1': false}));
    testWidgets('splash $tag', (t) => shot(t, 'splash_$tag', b, SplashScreen(onDone: () {})));
    testWidgets('about $tag', (t) => shot(t, 'about_$tag', b, const AboutScreen()));
    testWidgets('home end $tag', (t) => shot(t, 'home_end_$tag', b, const HomeScreen(), scrollToEnd: true));
    testWidgets('insights $tag', (t) => shot(t, 'insights_$tag', b, const InsightsScreen(), extraPrefs: {'insights.v1': _sampleInsights()}));
    testWidgets('reader $tag', (t) => shot(t, 'reader_$tag', b, ReaderScreen(surah: _surahs[66], autoplay: false), extraPrefs: {'scene': 'off'}));
    // The reader growing out of the mini player, and being pulled back down.
    testWidgets('player opening $tag', (t) => shot(t, 'player_opening_$tag', b, const HomeScreen(), act: (t) async {
          await t.tap(find.text('Surah 67').last);
          await t.pump();
          await t.pump(const Duration(milliseconds: 160));
        }));
    testWidgets('player tucked $tag', (t) => shot(t, 'player_tucked_$tag', b, ReaderScreen(surah: _surahs[66], autoplay: false), act: (t) async {
          final g = await t.startGesture(t.getCenter(find.text('Al-Mulk').last));
          for (var i = 0; i < 12; i++) {
            await g.moveBy(const Offset(0, 30));
            await t.pump(const Duration(milliseconds: 16));
          }
          await g.up();
          for (var i = 0; i < 60; i++) {
            await t.pump(const Duration(milliseconds: 16));
          }
        }));
    testWidgets('other apps $tag', (t) => shot(t, 'other_apps_$tag', b, const SettingsScreen(), act: (t) async {
          await t.scrollUntilVisible(find.text('Our other apps'), 300, scrollable: find.byType(Scrollable).first);
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(find.text('Our other apps'));
          for (var i = 0; i < 40; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
            await t.pump(const Duration(milliseconds: 16));
          }
        }));
    testWidgets('settings sazen $tag', (t) => shot(t, 'settings_sazen_$tag', b, const SettingsScreen(), act: (t) async {
          await t.scrollUntilVisible(find.text('Our other apps'), 300, scrollable: find.byType(Scrollable).first);
          await t.pump(const Duration(milliseconds: 100));
        }));
    testWidgets('scene sheet $tag', (t) => shot(t, 'scene_sheet_$tag', b, ReaderScreen(surah: _surahs[66], autoplay: false), act: (t) async {
          await t.tap(find.byTooltip('Background'));
          for (var i = 0; i < 40; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
            await t.pump(const Duration(milliseconds: 16));
          }
        }));
    // Background scenes: in tests the video can't load, so the poster shows.
    for (final scene in ['rain', 'birds']) {
      testWidgets('reader $scene $tag', (t) => shot(t, 'reader_${scene}_$tag', b, ReaderScreen(surah: _surahs[66], autoplay: false), extraPrefs: {'scene': scene}));
      testWidgets('home $scene $tag', (t) => shot(t, 'home_${scene}_$tag', b, const HomeScreen(), extraPrefs: {'scene': scene}));
    }
  }
}

String _sampleInsights() {
  final s = ListeningStats.empty();
  final now = DateTime.now();
  const week = [900, 0, 1500, 2400, 600, 1800, 1320, 0, 300, 2000, 1200];
  for (final (i, v) in week.indexed) {
    s.daily[ListeningStats.keyOf(now.subtract(Duration(days: i)))] = v;
  }
  s.perSurah.addAll({67: 4200, 36: 3100, 18: 2600, 55: 1500, 1: 900, 56: 700, 2: 400});
  s.completed.addAll({67: 6, 36: 3, 1: 9, 55: 2});
  for (var h = 0; h < 24; h++) {
    s.hours[h] = h >= 21 || h < 2 ? 1500 : (h >= 5 && h < 8 ? 900 : 120);
  }
  return jsonEncode(s.toJson());
}
