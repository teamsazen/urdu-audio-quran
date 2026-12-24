import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/common.dart';
import 'settings_screen.dart';

/// The reader's "Aa" sheet: text size only, in the app's own sheet over the
/// blurred page. Next surah and appearance live in Settings.
Future<void> showTextSizeSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _TextSizeSheet());

class _TextSizeSheet extends ConsumerStatefulWidget {
  const _TextSizeSheet();

  @override
  ConsumerState<_TextSizeSheet> createState() => _TextSizeSheetState();
}

class _TextSizeSheetState extends ConsumerState<_TextSizeSheet> {
  /// The size under the finger. The sample here follows it live; the reader
  /// reflows once, when the finger lifts, so dragging stays smooth.
  double? _size;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final size = ref.watch(settingsProvider.select((s) => s.urduSize));
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Text size', style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextSizeControl(
            size: _size ?? size,
            onChanged: (v) => setState(() => _size = v),
            onChangeEnd: (v) {
              ref.read(settingsProvider.notifier).setUrduSize(v);
              setState(() => _size = null);
            },
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: PillButton(label: 'Done', onTap: () => Navigator.of(context).pop()),
          ),
        ],
      ),
    );
  }
}
