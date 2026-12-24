<div align="center">
  <p><a href="https://play.google.com/store/apps/details?id=com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan"><img src=".github/readme/icon.png" alt="Urdu Audio Quran app icon: an open book wearing green headphones" width="112" height="112"></a></p>
  <h1>Urdu Audio Quran</h1>
  <p>Listen to the Urdu translation of the Holy Quran and read every word as it is spoken.<br>All 114 surahs, offline, free and with no ads.</p>
  <p><a href="https://play.google.com/store/apps/details?id=com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan"><img src=".github/readme/google-play.svg" alt="Google Play" width="220" height="60"></a></p>
</div>

<p align="center">
  <img src=".github/readme/home-light.png" alt="Home in light mode" width="24%">
  <img src=".github/readme/reader-light.png" alt="The reader with the spoken word highlighted, showing sample text" width="24%">
  <img src=".github/readme/insights-dark.png" alt="Listening insights in dark mode" width="24%">
  <img src=".github/readme/home-dark.png" alt="Home in dark mode" width="24%">
</p>

<sub>Rendered from this repository with sample text and sample listening data.</sub>

## Features

- **Word by word**: each word lights up as it is spoken, and the page follows
  the voice. Tap a word to jump to it
- **Search** surahs in the spelling you know (Yaseen, Yasin, Mulk, Tabarak), by
  number or number of ayahs, or find an Urdu word inside the translation
- **Background playback** with lock screen controls, and continue where you stopped
- **Calm backgrounds** with their own soft sound
- **Listening insights**: time, streaks and most listened surahs
- **Light and dark themes**, and adjustable Nastaleeq text

## Audio and text

**The recordings, the transcripts and the background videos are not in this
repository.** They are not covered by its license. A fresh clone builds and
runs, and shows all 114 surahs; until you add content, playback and the
reader's text show an error message, and backgrounds are a plain dark tint.

To build with your own content, use recordings you have the right to use:

1. Put them in `audio/` as `001.mp3` to `114.mp3`.
2. Transcribe them with word timings (needs an
   [ElevenLabs](https://elevenlabs.io) API key and `pip install requests`):
   `ELEVENLABS_API_KEY=… python3 transcribe.py --all`
3. Check them: `python3 check_transcripts.py`. Fix mis-heard words in
   `transcripts/corrections.json`:
   `{"001": [{"find": "wrong words", "replace": "right words"}]}`
4. Build the app's data: `python3 export_app_data.py`

Backgrounds are optional: `rain` and `birds`, each as `.mp4`, `.jpg` and `.m4a`,
in `assets/scenes/`. Git ignores all of these files, so they stay on your computer.

## Build

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.13.7
or newer. Android 9 and up; for iOS, choose your own team in Xcode.

```bash
flutter pub get
flutter test
flutter run
```

Firebase is optional and not set up here, so analytics, push messages and online
sync are off. To use your own project, run `flutterfire configure` and deploy
`firestore.rules`.

`flutter test tool/render_screens_test.dart` renders the screens to `build/previews/`.

## Privacy

No account and no ads. The published app uses Firebase for anonymous usage
statistics, notifications and an optional backup of listening insights. See the
[privacy policy](https://urduquran.teamsazen.com/privacy).

## Credits

The published app plays the Urdu translation recited by **Shamshad Ali Khan**,
with text transcribed using [ElevenLabs](https://elevenlabs.io).

Fonts: [Google Sans](https://fonts.google.com/specimen/Google+Sans) (SIL OFL 1.1),
[Jameel Noori Nastaleeq](https://urdufonts.net/fonts/jameel-noori-nastaleeq-regular),
PDMS Saleem Quran, and a surah name font. Each keeps its own terms.

## License & Branding

The source code is licensed under [MIT](LICENSE). The **Urdu Audio Quran name,
logo, app icons and artwork are not licensed for reuse as your own branding**; see
the [branding policy](BRANDING.md). Third-party content keeps its own terms.

## Contributing

Corrections, tested fixes and clear improvements are welcome. Please read
[CONTRIBUTING.md](CONTRIBUTING.md) first.
