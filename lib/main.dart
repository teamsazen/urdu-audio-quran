import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/settings.dart';
import 'features/insights/insights_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan.playback',
    androidNotificationChannelName: 'Playback',
    androidNotificationOngoing: true,
    androidNotificationIcon: 'mipmap/ic_launcher',
  );
  final prefs = await SharedPreferences.getInstance();
  // Store-screenshot test builds only: `--dart-define=SEED_INSIGHTS=true`.
  if (const bool.fromEnvironment('SEED_INSIGHTS')) await seedSampleInsights(prefs);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const UrduAudioQuranApp(),
    ),
  );
}
