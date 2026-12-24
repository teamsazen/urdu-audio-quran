<div align="center">
  <p><a href="https://play.google.com/store/apps/details?id=com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan"><img src=".github/readme/icon.png" alt="Urdu Audio Quran app icon: an open book wearing green headphones" width="112" height="112"></a></p>
  <h1>Urdu Audio Quran</h1>
  <p>Listen to the Urdu translation of the Holy Quran and read every word as it is spoken.<br>All 114 surahs, offline, free and with no ads.</p>
  <p><a href="https://play.google.com/store/apps/details?id=com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan"><img src=".github/readme/google-play.svg" alt="Google Play" width="220" height="60"></a></p>
  <p>
    <a href="https://urduquran.teamsazen.com"><img src="https://img.shields.io/badge/website-urduquran.teamsazen.com-0F6B4F" alt="Website"></a>
    <img src="https://img.shields.io/badge/Android-9%2B-3DDC84?logo=android&logoColor=white" alt="Android 9 and up">
    <img src="https://img.shields.io/badge/Flutter-Android%20%26%20iOS-02569B?logo=flutter&logoColor=white" alt="Built with Flutter for Android and iOS">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License"></a>
  </p>
  <p>
    <a href="#features">Features</a> ·
    <a href="#how-it-works">How it works</a> ·
    <a href="#build">Build</a> ·
    <a href="#audio-and-text">Audio and text</a> ·
    <a href="#contributing">Contributing</a>
  </p>
</div>

<p align="center" dir="rtl">قرآن مجید کا اردو ترجمہ سنیں، اور ہر لفظ ساتھ ساتھ پڑھیں۔</p>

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

## How it works

Every surah has a transcript in which each word carries its start and end time.
While the audio plays, the app follows the position many times a second, lights
up the word being said and scrolls to its line. Searching inside the
translation uses the same text, so a result opens at the moment it is spoken.

| Folder | What is in it |
| --- | --- |
| `lib/features/reader` | The word by word reader |
| `lib/features/player` | Playback, lock screen controls and the mini player |
| `lib/features/search` | Surah search in many spellings, and search inside the text |
| `lib/features/insights` | Listening time, streaks and favourites |
| `lib/features/scenes` | The moving backgrounds and their sound |
| `lib/core` | Theme, settings and the optional Firebase parts |
| `assets/data/surahs.json` | The 114 surahs: names, meanings and other spellings |
| `*.py` | Turn recordings into timed text for the app |

Built with Flutter, [Riverpod](https://riverpod.dev) and
[just_audio](https://pub.dev/packages/just_audio).

## Build

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.13.7
or newer. Android 9 and up; for iOS, choose your own team in Xcode.

```bash
git clone https://github.com/teamsazen/urdu-audio-quran.git
cd urdu-audio-quran
flutter pub get
flutter test
flutter run
```

Firebase is optional and not set up here, so analytics, push messages and online
sync are off. To use your own project, run `flutterfire configure` and deploy
`firestore.rules`.

`flutter test tool/render_screens_test.dart` renders the screens to `build/previews/`.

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

## Website

[urduquran.teamsazen.com](https://urduquran.teamsazen.com) shows what the app does.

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

## More from us

Free and open source, with no ads.

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <br>
      <a href="https://github.com/teamsazen/rafeeq"><img src=".github/readme/apps/rafeeq.png" alt="Rafeeq app icon" width="96" height="96"></a><br><br>
      <a href="https://github.com/teamsazen/rafeeq"><b>Rafeeq</b></a><br>
      <b>Quran &amp; Prayer Times</b><br><br>
      Quran, prayer times with adhan, Qibla and Hijri calendar<br><br>
      <div align="left">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Source code&nbsp;&nbsp;&nbsp;<a href="https://github.com/teamsazen/rafeeq/tree/main/android"><img src=".github/readme/icons/android.svg" alt="Rafeeq Android source code" title="Rafeeq Android source code" width="30" height="30" align="absmiddle"></a>&nbsp;&nbsp;&nbsp;<a href="https://github.com/teamsazen/rafeeq/tree/main/ios"><img src=".github/readme/icons/apple.svg" alt="Rafeeq iOS source code" title="Rafeeq iOS source code" width="30" height="30" align="absmiddle"></a><br><br>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Links&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<a href="https://play.google.com/store/apps/details?id=com.satechdev.rafeeqapp"><img src=".github/readme/icons/google-play.svg" alt="Rafeeq on Google Play" title="Rafeeq on Google Play" width="30" height="30" align="absmiddle"></a>&nbsp;&nbsp;&nbsp;<a href="https://rafeeq.teamsazen.com"><img src=".github/readme/icons/website.svg" alt="Rafeeq website" title="Rafeeq website" width="30" height="30" align="absmiddle"></a></div>
      <br>
    </td>
    <td align="center" valign="top" width="33%">
      <br>
      <a href="https://github.com/teamsazen/asmaulhusna"><img src=".github/readme/apps/asmaulhusna.png" alt="Asma'ul Husna app icon" width="96" height="96"></a><br><br>
      <a href="https://github.com/teamsazen/asmaulhusna"><b>Asma'ul Husna</b></a><br>
      <b>99 Names</b><br><br>
      Learn the 99 Names of Allah with flashcards and tasbih<br><br>
      <div align="left">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Source code&nbsp;&nbsp;&nbsp;<a href="https://github.com/teamsazen/asmaulhusna/tree/main/native"><img src=".github/readme/icons/android.svg" alt="Asma'ul Husna Android source code" title="Asma'ul Husna Android source code" width="30" height="30" align="absmiddle"></a><br><br>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Links&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<a href="https://play.google.com/store/apps/details?id=com.muzamil.asmaulhusna"><img src=".github/readme/icons/google-play.svg" alt="Asma'ul Husna on Google Play" title="Asma'ul Husna on Google Play" width="30" height="30" align="absmiddle"></a>&nbsp;&nbsp;&nbsp;<a href="https://asmaulhusna.teamsazen.com"><img src=".github/readme/icons/website.svg" alt="Asma'ul Husna website" title="Asma'ul Husna website" width="30" height="30" align="absmiddle"></a></div>
      <br>
    </td>
    <td align="center" valign="top" width="33%">
      <br>
      <a href="https://github.com/teamsazen/fajrbuddy"><img src=".github/readme/apps/fajrbuddy.png" alt="FajrBuddy app icon" width="96" height="96"></a><br><br>
      <a href="https://github.com/teamsazen/fajrbuddy"><b>FajrBuddy</b></a><br>
      <b>Mission Alarms</b><br><br>
      A Fajr alarm that stops only when you are truly awake<br><br>
      <div align="left">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Source code&nbsp;&nbsp;&nbsp;<a href="https://github.com/teamsazen/fajrbuddy/tree/main/ios"><img src=".github/readme/icons/apple.svg" alt="FajrBuddy iOS source code" title="FajrBuddy iOS source code" width="30" height="30" align="absmiddle"></a><br><br>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Not on the App Store yet</div>
      <br>
    </td>
  </tr>
</table>
