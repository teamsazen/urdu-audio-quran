import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/cloud/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/common.dart';

/// Where users report mistakes in the text.
const kReportEmail = 'teamsazen@gmail.com';

const _seenKey = 'firstNoteSeen.v1';

/// Opens an email draft to report a mistake in the text or audio.
Future<bool> reportMistake() {
  analytics.reportMistake();
  return launchUrl(
    Uri(
      scheme: 'mailto',
      path: kReportEmail,
      query:
          'subject=${Uri.encodeComponent('Urdu Audio Quran: mistake report')}'
          '&body=${Uri.encodeComponent('Surah:\nTime in the audio (e.g. 2:15):\nWhat is wrong:\n\n')}',
    ),
    mode: LaunchMode.externalApplication,
  );
}

/// Shows the one-time note about the transcribed text, the first time Home
/// opens after install. Never again once it has been acknowledged.
Future<void> maybeShowFirstLaunchNote(BuildContext context, SharedPreferences prefs) async {
  if (prefs.getBool(_seenKey) ?? false) return;
  await showAppSheet<void>(context, dismissible: false, builder: (_) => const _Note());
  await prefs.setBool(_seenKey, true);
}

class _Note extends StatelessWidget {
  const _Note();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    void close() => Navigator.of(context).pop();
    return SheetBody(
      leading: const BrandLogo(size: 92, duration: Duration(milliseconds: 900), delay: Duration(milliseconds: 200)),
      title: 'A note before you begin',
      message:
          'The word-by-word Urdu text in this app was prepared from the audio with great care, '
          'using speech-to-text tools. Still, a mistake may have slipped in, from us or from the tools '
          'we used. If you notice anything wrong, please let us know so we can correct it.',
      extra: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(kRadiusCard)),
        child: Column(
          children: [
            Text(
              'اس کی تیاری میں ہم سے یا ہمارے استعمال کیے گئے ٹولز سے کہیں بھی کوئی غلطی ہوئی ہو تو اللہ تعالیٰ معاف فرمائے۔ کوئی غلطی جان بوجھ کر نہیں کی گئی۔',
              style: urduStyle(21, p.ink, height: 1.9),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 4),
            Text(
              'If any mistake was made, by us or by the tools we used to prepare this, we hope Allah forgives it. None was ever intended.',
              style: t.bodySmall!.copyWith(fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      primary: PillButton(label: 'Begin listening', onTap: close),
      secondary: PillButton(
        label: 'Report a mistake',
        icon: Icons.mail_outline_rounded,
        filled: false,
        onTap: () async {
          close();
          await reportMistake();
        },
      ),
    );
  }
}
