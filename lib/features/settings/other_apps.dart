import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/common.dart';

/// Sazen's website.
final sazenWebsite = Uri.https('teamsazen.com');

/// Our apps and games that are live on Google Play (the same list Rafeeq
/// shows, with Rafeeq itself in place of this app).
const otherApps = [
  (name: 'Rafeeq', icon: 'rafeeq', package: 'com.satechdev.rafeeqapp'),
  (name: '99 Names', icon: 'asmaul_husna', package: 'com.muzamil.asmaulhusna'),
  (name: 'Quran Khatam Tracker', icon: 'quran_khatam_tracker', package: 'com.quran.khatam.tracker'),
  (name: 'SalahLog', icon: 'salah_log', package: 'com.track_prayer'),
  (name: 'Budget AI', icon: 'budget_ai', package: 'com.budgetai.android'),
  (name: 'FM Crafts', icon: 'fm_crafts', package: 'com.fmcrafts.fmcrafts'),
  (name: 'Exit Rush', icon: 'exit_rush', package: 'com.sazen.exit.rush'),
];

/// Opens [uri] outside the app; a short note if nothing can open it.
Future<void> openExternal(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object catch (_) {}
  if (!ok) messenger?.showSnackBar(SnackBar(content: Text('Couldn’t open ${uri.host}')));
}

/// An app's page: the Play Store app when there is one, else the web page.
Future<void> _openApp(BuildContext context, String package) async {
  try {
    if (await launchUrl(Uri.parse('market://details?id=$package'), mode: LaunchMode.externalApplication)) return;
  } on Object catch (_) {}
  if (context.mounted) await openExternal(context, Uri.https('play.google.com', '/store/apps/details', {'id': package}));
}

/// The "Our other apps" sheet: every app as an icon in a grid.
Future<void> showOtherAppsSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _OtherAppsSheet());

class _OtherAppsSheet extends StatelessWidget {
  const _OtherAppsSheet();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Our other apps', style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('Made by Sazen · Tap one to see it on Google Play', style: t.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 8,
              childAspectRatio: 0.82,
              children: [for (final app in otherApps) _AppTile(name: app.name, icon: app.icon, onTap: () => _openApp(context, app.package))],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: PillButton(label: 'Done', filled: false, onTap: () => Navigator.of(context).pop()),
          ),
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({required this.name, required this.icon, required this.onTap});

  final String name;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: '$name on Google Play',
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kRadiusCard),
              border: Border.all(color: p.line, width: 0.5),
            ),
            child: Image.asset('assets/other_apps/$icon.webp', fit: BoxFit.cover, cacheWidth: 192),
          ),
          const SizedBox(height: 8),
          Text(name, style: t.labelMedium, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
