import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/common.dart';
import 'scene.dart';
import 'scene_look.dart';

/// The reader's background sheet: which scene plays behind the words, and
/// how loud its own sound is.
Future<void> showSceneSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _SceneSheet());

class _SceneSheet extends ConsumerWidget {
  const _SceneSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final settings = ref.watch(sceneSettingsProvider);
    final controller = ref.read(sceneSettingsProvider.notifier);
    final on = settings.scene != Scene.off;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Background', style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('Moves and sounds only while the surah plays', style: t.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final s in Scene.values) ...[
                  if (s != Scene.values.first) const SizedBox(width: 10),
                  Expanded(
                    child: _SceneCard(
                      scene: s,
                      selected: s == settings.scene,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        controller.setScene(s);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          AnimatedSize(
            duration: kStateDuration,
            curve: kEaseOut,
            alignment: Alignment.topCenter,
            child: on
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${settings.scene.label} sound', style: t.labelMedium!.copyWith(color: p.inkMuted)),
                        Row(
                          children: [
                            Icon(Icons.volume_off_rounded, size: 18, color: p.inkMuted),
                            Expanded(
                              child: Slider(value: settings.volume, onChanged: controller.setVolume, onChangeEnd: (v) => controller.setVolume(v, save: true)),
                            ),
                            Icon(Icons.volume_up_rounded, size: 18, color: p.inkMuted),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: PillButton(label: 'Done', onTap: () => Navigator.of(context).pop()),
          ),
        ],
      ),
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({required this.scene, required this.selected, required this.onTap});

  final Scene scene;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final off = scene == Scene.off;
    return Semantics(
      button: true,
      selected: selected,
      label: '${scene.label} background',
      child: Pressable(
        onTap: onTap,
        scale: 0.96,
        child: AspectRatio(
          aspectRatio: 0.78,
          child: AnimatedContainer(
            duration: kStateDuration,
            curve: kEaseOut,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(kRadiusCard)),
            // Over the poster, not under it, so the whole outline shows.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kRadiusCard),
              border: Border.all(color: selected ? p.accent : p.line, width: selected ? 2.5 : 0.5),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (!off) ...[
                  Image.asset(scene.poster, fit: BoxFit.cover, cacheWidth: 300, errorBuilder: (_, _, _) => ColoredBox(color: SceneLook.of(scene)!.tint)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xB3000000)], stops: [0.4, 1]),
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisAlignment: off ? MainAxisAlignment.center : MainAxisAlignment.end,
                    crossAxisAlignment: off ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                    children: [
                      Icon(scene.icon, size: off ? 24 : 18, color: off ? p.inkMuted : Colors.white),
                      const SizedBox(height: 4),
                      Text(scene.label, style: t.labelLarge!.copyWith(color: off ? p.ink : Colors.white)),
                    ],
                  ),
                ),
                if (selected)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      child: Icon(Icons.check_rounded, size: 14, color: p.onAccent),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
