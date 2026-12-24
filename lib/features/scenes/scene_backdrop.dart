import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import 'scene.dart';
import 'scene_look.dart';

/// Fills its space with the chosen scene: the poster at once, the shared
/// looping video fading in over it once it is ready. Nothing when the scene
/// is off. Draws no scrim: each place adds the one its text needs.
class SceneBackdrop extends ConsumerWidget {
  const SceneBackdrop({super.key, this.alignment = Alignment.center});

  /// Which part of the tall scene stays in view in a wide space.
  final Alignment alignment;

  static Widget _fill(Widget? current, List<Widget> previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(sceneProvider);
    if (view.scene == Scene.off) return const SizedBox.shrink();
    // The moving scene is decoration: reduced motion keeps the still poster.
    final video = MediaQuery.disableAnimationsOf(context) ? null : view.video;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            layoutBuilder: _fill,
            child: Image.asset(
              view.scene.poster,
              key: ValueKey(view.scene),
              fit: BoxFit.cover,
              alignment: alignment,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => ColoredBox(color: SceneLook.of(view.scene)!.tint),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            layoutBuilder: _fill,
            child: video == null
                ? const SizedBox.shrink()
                : FittedBox(
                    key: ValueKey(video),
                    fit: BoxFit.cover,
                    alignment: alignment,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(width: video.value.size.width, height: video.value.size.height, child: VideoPlayer(video)),
                  ),
          ),
        ],
      ),
    );
  }
}

/// While [on], the scene with its wash over it ([wash] picks which), fading
/// in and out. Nothing while off or when no scene is chosen.
class SceneLayer extends ConsumerWidget {
  const SceneLayer({super.key, required this.on, required this.wash, this.alignment = Alignment.center});

  final bool on;
  final Gradient Function(SceneLook look) wash;
  final Alignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scene = ref.watch(sceneProvider.select((v) => v.scene));
    final look = on ? SceneLook.of(scene) : null;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: look == null
          ? const SizedBox.expand()
          : Stack(
              key: ValueKey(scene),
              fit: StackFit.expand,
              children: [
                SceneBackdrop(alignment: alignment),
                DecoratedBox(decoration: BoxDecoration(gradient: wash(look))),
              ],
            ),
    );
  }
}

/// [child] in the scene's colours while [on] (light text, the scene's
/// highlight), easing between the two looks.
class SceneThemed extends ConsumerWidget {
  const SceneThemed({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = on ? SceneLook.of(ref.watch(sceneProvider.select((v) => v.scene))) : null;
    return AnimatedTheme(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      data: look?.theme ?? Theme.of(context),
      child: child,
    );
  }
}
