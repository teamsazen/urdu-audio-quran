import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/chrome.dart';
import '../../widgets/brand_logo.dart';

/// A plain reading page: an intro, then headed paragraphs. Text is selectable.
class _DocScreen extends StatelessWidget {
  const _DocScreen({required this.title, required this.intro, required this.sections, this.header, this.footer});

  final String title;
  final String intro;
  final List<(String, String)> sections;
  final Widget? header;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final body = t.bodyLarge!.copyWith(height: 1.5, color: context.palette.inkMuted);
    return LargeTitlePage(
      title: title,
      showBack: true,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(kGutter + 4, 4, kGutter + 4, 32),
          sliver: SliverToBoxAdapter(
            child: SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ?header,
                  Text(intro, style: body.copyWith(color: context.palette.ink)),
                  for (final (h, b) in sections) ...[
                    const SizedBox(height: 24),
                    Text(h, style: t.titleMedium),
                    const SizedBox(height: 6),
                    Text(b, style: body),
                  ],
                  if (footer != null) ...[const SizedBox(height: 32), footer!],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _DocScreen(
      title: 'About',
      header: Padding(
        padding: const EdgeInsets.only(bottom: 24, top: 8),
        child: Center(
          child: Column(
            children: [
              const BrandLogo(size: 128, delay: Duration(milliseconds: 150)),
              const SizedBox(height: 12),
              Text('Urdu Audio Quran', style: Theme.of(context).textTheme.titleLarge),
              Text('اردو آڈیو قرآن', style: urduStyle(18, p.inkMuted, height: 1.6), textDirection: TextDirection.rtl),
            ],
          ),
        ),
      ),
      footer: const _ElevenLabsCredit(),
      intro: 'Listen to the Urdu translation of the Holy Quran and follow every word as it is spoken.',
      sections: const [
        ('Follow along', 'Each surah\'s audio comes with its written text, timed word by word. As the recitation plays, the current word lights up and the page keeps pace with the voice. Tap any word to jump to it.'),
        ('Find any surah', 'Search by a surah\'s name in whatever spelling comes to mind, by its number, or by its meaning. Type an Urdu word to search inside the translation itself.'),
        ('Works offline', 'All 114 surahs, their audio and their text are inside the app. Listening and reading never need the internet.'),
        ('About the text', 'The written text was made from the audio with speech-to-text and then checked for common mistakes. Small errors may remain; the audio is always the reference. For study, please also consult a printed translation.'),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => const _DocScreen(
        title: 'Privacy',
        intro: 'Urdu Audio Quran collects as little as it can, never sells anything, and works fully offline.',
        sections: [
          ('No accounts', 'There is no sign-up and no login. When the app is online it gets an anonymous ID from Google Firebase, so it can tell installs apart. It is not linked to your name, email or phone number.'),
          ('Usage analytics', 'The app uses Google Firebase Analytics to learn how it is used, for example which screens are opened, which surahs are played or finished, and which settings are chosen. This helps us improve the app. It is never used for advertising, and there are no ads in the app.'),
          ('Notifications', 'If you allow notifications, the app stores a notification token with your anonymous ID, so we can now and then send a short note, like a correction to the text or news about the app. You can turn them off at any time in Settings. While audio plays, the app also shows playback controls on the lock screen and in the notification area.'),
          ('Online sync', 'Off unless you turn it on in Settings. When on, a copy of your listening history for Insights (time listened per day, per surah and per hour) is saved with your anonymous ID, once a day when the app opens. Turning it off stops any further copies.'),
          ('Update checks', 'About once a day, if you are online, the app asks Google Play or the App Store whether a newer version is available. Only the app\'s identifier and your store region are involved.'),
          ('Stored on your phone', 'Your choices (theme, text size, background scene, auto-play), the surah and position you last listened to, and your listening history for Insights are saved on this device. You can reset Insights at any time. Closing the player clears the saved position, and uninstalling the app removes everything on the phone.'),
          ('Security', 'Data sent to Firebase is encrypted in transit, and each install can only read and write its own record.'),
          ('Changes', 'If this policy ever changes, the new version will be shown here in the app.'),
        ],
      );
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) => const _DocScreen(
        title: 'Terms',
        intro: 'By using Urdu Audio Quran you agree to these terms.',
        sections: [
          ('Personal use', 'The app is provided free for personal listening, reading and study.'),
          ('Content', 'The Urdu translation and its audio recitation belong to their respective rights holders. Please do not copy, redistribute or sell the audio or text from the app.'),
          ('Accuracy', 'The word-by-word text was produced from the audio and may contain small transcription errors. It is a listening aid, not a replacement for an authoritative printed translation.'),
          ('No warranty', 'The app is provided as it is, without warranties of any kind. The developers are not liable for any loss arising from its use.'),
          ('Changes', 'These terms may be updated with new versions of the app. Continuing to use the app means accepting the updated terms.'),
        ],
      );
}

/// Credits at the foot of About: the reciter and audio source, and ElevenLabs
/// for the transcripts. Names of sites are links.
class _ElevenLabsCredit extends StatefulWidget {
  const _ElevenLabsCredit();

  @override
  State<_ElevenLabsCredit> createState() => _ElevenLabsCreditState();
}

class _ElevenLabsCreditState extends State<_ElevenLabsCredit> {
  final _taps = <TapGestureRecognizer>[];

  TapGestureRecognizer _link(String url) {
    final r = TapGestureRecognizer()..onTap = () => _open(Uri.parse(url));
    _taps.add(r);
    return r;
  }

  late final _quran = _link('https://quran.net');
  late final _eleven = _link('https://elevenlabs.io');

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Couldn’t open ${uri.host}')));
    }
  }

  @override
  void dispose() {
    for (final r in _taps) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final body = t.bodyLarge!.copyWith(height: 1.5, color: p.inkMuted);
    final link = body.copyWith(color: p.accent, fontWeight: FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('The audio', style: t.titleMedium),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            style: body,
            children: [
              const TextSpan(text: 'The Urdu translation is recited by '),
              TextSpan(text: 'Shamshad Ali Khan', style: body.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
              const TextSpan(text: '. The audio recordings were taken from '),
              TextSpan(text: 'quran.net', style: link, recognizer: _quran),
              const TextSpan(text: '. May Allah reward everyone who made them possible.'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('With thanks', style: t.titleMedium),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            style: body,
            children: [
              const TextSpan(text: 'The word-by-word text in this app was prepared with '),
              TextSpan(text: 'ElevenLabs', style: link, recognizer: _eleven),
              const TextSpan(
                text: ' speech-to-text, entirely within their free tier. We are grateful to them for making such a capable tool '
                    'available to everyone, free of charge.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
