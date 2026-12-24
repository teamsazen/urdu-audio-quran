import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/features/home/app_shortcuts.dart';
import 'package:urdu_audio_quran/features/home/moments.dart';

void main() {
  test('moments by title and keyword', () {
    expect(momentsMatching('Friday'), [0]);
    expect(momentsMatching('sleep'), [1]);
    expect(momentsMatching('Before Sleep'), [1]);
    expect(momentsMatching('heart'), [2]);
    expect(momentsMatching('heart of the quran'), [2]);
    expect(momentsMatching('gratitude'), [3]);
    expect(momentsMatching('The Opening'), [4]);
    expect(momentsMatching('provision'), [5]);
    expect(momentsMatching('fr'), isEmpty); // too short
    expect(momentsMatching('mulk'), isEmpty);
  });

  test('app pages and settings by name', () {
    expect(shortcutsMatching('settings'), contains(AppShortcut.settings));
    expect(shortcutsMatching('insights'), [AppShortcut.insights]);
    expect(shortcutsMatching('privacy'), contains(AppShortcut.privacy));
    expect(shortcutsMatching('terms'), [AppShortcut.terms]);
    expect(shortcutsMatching('playback speed'), isEmpty);
    expect(shortcutsMatching('text size'), [AppShortcut.textSize]);
    expect(shortcutsMatching('next surah'), [AppShortcut.autoplay]);
    expect(shortcutsMatching('licenses'), [AppShortcut.licences]);
    expect(shortcutsMatching('open source'), [AppShortcut.licences]);
    expect(shortcutsMatching('theme'), [AppShortcut.theme]);
    expect(shortcutsMatching('dark mode'), [AppShortcut.theme]);
    expect(shortcutsMatching('mulk'), isEmpty);
    expect(shortcutsMatching('67'), isEmpty);
  });
}
