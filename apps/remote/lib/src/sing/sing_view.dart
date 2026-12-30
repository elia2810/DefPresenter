import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/link.dart';
import '../state/settings.dart';

/// Le parole mentre si canta: quella di adesso e quella dopo.
class SingView extends ConsumerWidget {
  const SingView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = FormFactor.of(context);
    final live = ref.watch(linkProvider.select((l) => l.live?.live));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: form.side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: form.gap,
        children: [
          Expanded(
            child: live == null ? const _Waiting() : _Verses(live, form),
          ),
          if (live != null) const _TextSize(),
        ],
      ),
    );
  }
}

class _Verses extends ConsumerWidget {
  const _Verses(this.live, this.form);

  final LiveItem live;
  final FormFactor form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (two, size) = ref.watch(
      settingsProvider.select((s) => (s.twoVerses, s.textSize)),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      child: VerseStage(
        // Un altro canto non deve sembrare una strofa in più.
        key: ValueKey((live.songId, live.bookId, live.chapter, live.title)),
        index: live.index,
        showNext: two,
        sideBySide: form == FormFactor.wide,
        fontSize: form.verseSize * RemoteSettings.textScales[size],
        padding: form.isPhone
            ? const EdgeInsets.symmetric(horizontal: 20, vertical: 18)
            : const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        endText: live.bookId == null
            ? 'Il canto finisce qui.'
            : 'Il capitolo finisce qui.',
        verses: [
          for (final slide in live.slides)
            Verse(label: slide.label, lines: slide.text.split('\n')),
        ],
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text(
            'In attesa del PC',
            style: TextStyles.drill.copyWith(fontSize: 30, height: 36 / 30),
          ),
          Text(
            'Le parole compaiono qui appena parte un canto. Lo schermo resta '
            'acceso.',
            style: TextStyles.body.copyWith(
              fontSize: 18,
              color: context.colors.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _TextSize extends ConsumerWidget {
  const _TextSize();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(settingsProvider.select((s) => s.textSize));
    final last = RemoteSettings.textScales.length - 1;
    void set(int size) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(textSize: size));
    return Row(
      spacing: 8,
      children: [
        _Letter(
          label: 'Testo più piccolo',
          size: 16,
          onTap: size == 0 ? null : () => set(size - 1),
        ),
        _Letter(
          label: 'Testo più grande',
          size: 24,
          onTap: size == last ? null : () => set(size + 1),
        ),
        Expanded(
          child: Text(
            'Lo schermo resta acceso',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
        ),
      ],
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({required this.label, required this.size, required this.onTap});

  final String label;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedOpacity(
      duration: context.motion.fixed(Motion.color),
      opacity: onTap == null ? 0.4 : 1,
      child: Pressable(
        onTap: onTap,
        radius: Metrics.smallRadius,
        semanticLabel: label,
        builder: (context, state) => AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          scale: state.pressed ? 0.95 : 1,
          child: Surface(
            color: colors.card,
            radius: Metrics.smallRadius,
            constraints: BoxConstraints.tight(const Size(60, 48)),
            alignment: Alignment.center,
            child: Text(
              'A',
              textScaler: TextScaler.noScaling,
              style: TextStyles.strong.copyWith(fontSize: size, height: 1),
            ),
          ),
        ),
      ),
    );
  }
}
