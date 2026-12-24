import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/palette.dart';
import '../features/player/mini_player.dart';
import 'common.dart';

// ── Navigation bar ───────────────────────────────────────────────────────────

/// Compact navigation bar. Transparent over the top of the content; once
/// content scrolls beneath it, it frosts and gains a hairline. With a large
/// title on the page, the small centred title fades in only as the large one
/// scrolls away, like iOS.
class NavBar extends StatelessWidget implements PreferredSizeWidget {
  const NavBar({
    super.key,
    this.title,
    this.titleVisible = true,
    this.scrolled = false,
    this.showBack = false,
    this.leading,
    this.actions = const [],
  });

  /// Shown at the left when there is no back button (e.g. the app icon on Home).
  final Widget? leading;
  final String? title;
  final bool titleVisible;
  final bool scrolled;
  final bool showBack;
  final List<Widget> actions;

  static const height = 48.0;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ios = isCupertino(context);
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: height,
      backgroundColor: Colors.transparent,
      systemOverlayStyle: overlayStyle(Theme.of(context).brightness),
      flexibleSpace: _Frost(scrolled: scrolled),
      leadingWidth: showBack || leading != null ? 56 : 0,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: 6),
              child: BarButton(
                icon: ios ? Icons.arrow_back_ios_new_rounded : Icons.arrow_back_rounded,
                size: ios ? 22 : 24,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            )
          : leading == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(left: kGutter),
              child: Align(alignment: Alignment.centerLeft, child: leading),
            ),
      centerTitle: true,
      title: title == null
          ? null
          : AnimatedOpacity(
              opacity: titleVisible ? 1 : 0,
              duration: const Duration(milliseconds: 160),
              child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            ),
      actions: [...actions, const SizedBox(width: 6)],
      bottom: PreferredSize(
        preferredSize: Size.zero,
        child: AnimatedOpacity(
          opacity: scrolled ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: Container(height: 0.5, color: p.line),
        ),
      ),
    );
  }
}

class _Frost extends StatelessWidget {
  const _Frost({required this.scrolled});

  final bool scrolled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRect(
      child: BackdropFilter(
        enabled: scrolled,
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        // Only the frost's transparency animates (on scroll). The colour itself
        // follows the theme at once, so a theme switch reveals the bar together
        // with the rest of the screen instead of fading on its own.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: scrolled ? 0.82 : 1),
          duration: const Duration(milliseconds: 160),
          builder: (context, a, _) => ColoredBox(color: p.background.withValues(alpha: a), child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

/// A page with an iOS-style large title that collapses into the [NavBar].
class LargeTitlePage extends StatefulWidget {
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.slivers,
    this.showBack = false,
    this.leading,
    this.actions = const [],
    this.bottomBar,
    this.controller,
    this.keyboardDismiss = false,
    this.overlay,
  });

  final Widget? leading;

  /// Drawn over the content, under the navigation bar (e.g. a search scrim).
  final Widget? overlay;
  final String title;
  final List<Widget> slivers;
  final bool showBack;
  final List<Widget> actions;
  final Widget? bottomBar;
  final ScrollController? controller;
  final bool keyboardDismiss;

  @override
  State<LargeTitlePage> createState() => _LargeTitlePageState();
}

class _LargeTitlePageState extends State<LargeTitlePage> {
  late final ScrollController _own = ScrollController();
  ScrollController get _c => widget.controller ?? _own;
  bool _scrolled = false;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onScroll);
  }

  @override
  void dispose() {
    _c.removeListener(_onScroll);
    _own.dispose();
    super.dispose();
  }

  void _onScroll() {
    final o = _c.offset;
    final scrolled = o > 1, collapsed = o > 36;
    if (scrolled != _scrolled || collapsed != _collapsed) {
      setState(() {
        _scrolled = scrolled;
        _collapsed = collapsed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + NavBar.height;
    return Scaffold(
      extendBodyBehindAppBar: true,
      // The mini player floats over the list's tail rather than cutting it off.
      extendBody: true,
      appBar: NavBar(
        title: widget.title,
        titleVisible: _collapsed,
        scrolled: _scrolled,
        showBack: widget.showBack,
        leading: widget.leading,
        actions: widget.actions,
      ),
      // Whatever is playing stays one tap away on every page.
      bottomNavigationBar: widget.bottomBar ?? const MiniPlayer(),
      body: Stack(
        children: [
          CustomScrollView(
            controller: _c,
            keyboardDismissBehavior: widget.keyboardDismiss ? ScrollViewKeyboardDismissBehavior.onDrag : ScrollViewKeyboardDismissBehavior.manual,
            physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverPadding(padding: EdgeInsets.only(top: top)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
                  child: Semantics(header: true, child: Text(widget.title, style: Theme.of(context).textTheme.displaySmall)),
                ),
              ),
              ...widget.slivers,
              // Inside the body, the bottom padding includes the floating mini
              // player (when one is showing) as well as the home indicator, so
              // the last row always scrolls clear of both.
              SliverToBoxAdapter(child: Builder(builder: (c) => SizedBox(height: MediaQuery.paddingOf(c).bottom))),
            ],
          ),
          ?widget.overlay,
        ],
      ),
    );
  }
}

// ── Grouped lists ────────────────────────────────────────────────────────────

/// Small heading above a group.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(kGutter + 4, 24, kGutter + 4, 8)});

  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(text, style: t.titleLarge)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small muted note under a group.
class SectionFooter extends StatelessWidget {
  const SectionFooter(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(kGutter + 4, 8, kGutter + 4, 0),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// Inset grouped list: rows on one rounded card, separated by hairlines that
/// start where the row's text starts.
class InsetGroup extends StatelessWidget {
  const InsetGroup({super.key, required this.children, this.dividerIndent = 56, this.margin = const EdgeInsets.symmetric(horizontal: kGutter)});

  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kRadiusCard),
        child: ColoredBox(
          color: p.surface,
          child: Column(
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0)
                  Padding(
                    padding: EdgeInsets.only(left: dividerIndent),
                    child: Container(height: 0.5, color: p.line),
                  ),
                c,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Accent icon in a small rounded tile, leading a settings row.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.destructive = false});

  final IconData icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final error = Theme.of(context).colorScheme.error;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: destructive ? error.withValues(alpha: 0.12) : p.accentSoft, borderRadius: BorderRadius.circular(kRadiusSmall)),
      child: Swap(value: icon, child: Icon(icon, size: 18, color: destructive ? error : p.accent)),
    );
  }
}

/// A row in an [InsetGroup]: background highlight on press, never a scale.
class GroupRow extends StatelessWidget {
  const GroupRow({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.chevron,
    this.selected = false,
    this.destructive = false,
  });

  /// Red title and icon, for actions that erase something.
  final bool destructive;

  final String title;
  final IconData? icon;
  final String? subtitle;

  /// Current value, shown muted before the chevron.
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Defaults to true when the row navigates ([onTap] without [trailing]).
  final bool? chevron;

  /// Shows an accent checkmark (pick-one lists).
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final showChevron = chevron ?? (onTap != null && trailing == null);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        highlightColor: p.pressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: EdgeInsets.fromLTRB(icon == null ? kGutter : 14, 10, 12, 10),
            child: Row(
              children: [
                if (icon != null) ...[IconTile(icon!, destructive: destructive), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: destructive ? t.bodyLarge!.copyWith(color: Theme.of(context).colorScheme.error) : t.bodyLarge),
                      if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: t.bodySmall)],
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  Swap(
                    value: value!,
                    alignment: Alignment.centerRight,
                    child: Text(value!, style: t.bodyLarge!.copyWith(color: p.inkMuted, fontFeatures: kTabular)),
                  ),
                ],
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (onTap != null && chevron == false) ...[
                  const SizedBox(width: 8),
                  // Pick-one rows: the checkmark pops in on the new choice and fades off the old.
                  AnimatedScale(
                    scale: selected ? 1 : 0.6,
                    duration: const Duration(milliseconds: 200),
                    curve: kEaseOut,
                    child: AnimatedOpacity(
                      opacity: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(Icons.check_rounded, size: 22, color: p.accent),
                    ),
                  ),
                ] else if (selected) ...[const SizedBox(width: 8), Icon(Icons.check_rounded, size: 22, color: p.accent)],
                if (showChevron) ...[const SizedBox(width: 4), Icon(Icons.chevron_right_rounded, size: 22, color: p.inkFaint)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The iOS-style switch in the accent colour, on every platform.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CupertinoSwitch(
      value: value,
      activeTrackColor: p.accent,
      inactiveTrackColor: p.line,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v);
      },
    );
  }
}

/// Segmented control: the native sliding control on iOS, Material's on Android.
class AppSegmented<T extends Object> extends StatelessWidget {
  const AppSegmented({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  void _pick(T v) {
    if (v == value) return;
    HapticFeedback.selectionClick();
    onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    if (isCupertino(context)) {
      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<T>(
          groupValue: value,
          backgroundColor: p.sunken,
          thumbColor: Theme.of(context).brightness == Brightness.dark ? p.line : p.surface,
          padding: const EdgeInsets.all(3),
          children: {
            for (final e in options.entries)
              e.key: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  e.value,
                  style: t.labelMedium!.copyWith(color: e.key == value ? p.ink : p.inkMuted, fontFeatures: kTabular),
                ),
              ),
          },
          onValueChanged: (v) {
            if (v != null) _pick(v);
          },
        ),
      );
    }
    // Material: a sliding thumb too, so a change glides instead of jumping.
    final keys = options.keys.toList();
    final i = keys.indexOf(value);
    final n = keys.length;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(kRadiusSmall + 3)),
      child: Stack(
        children: [
          if (i >= 0)
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(kRadiusSmall)),
                ),
              ),
            ),
          Row(
            children: [
              for (final e in options.entries)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: e.key == value,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(kRadiusSmall),
                      onTap: () => _pick(e.key),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: t.labelMedium!.copyWith(color: e.key == value ? p.onAccent : p.ink, fontFeatures: kTabular),
                          child: Text(e.value, maxLines: 1),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
