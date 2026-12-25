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
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? ''));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: form.gap,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  live?.title ?? name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyles.strong.copyWith(
                    fontSize: 20,
                    height: 1.3,
                    color: context.colors.ink,
                  ),
                ),
              ),
              if (live != null)
                Text(
                  '${live.index + 1} di ${live.slides.length}',
                  style: TextStyles.body.copyWith(
                    fontSize: 15,
                    color: context.colors.ink,
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: live == null ? const _Waiting() : _Verses(live, form)),
        const _TextSize(),
      ],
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
            ? const EdgeInsets.symmetric(horizontal: 22, vertical: 20)
            : const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        endText: live.bookId == null ? 'Fine del canto' : 'Fine del brano',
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
  Widget build(BuildContext context) => GrowIn(
    child: Panel(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(
                'In attesa del PC',
                textAlign: TextAlign.center,
                style: TextStyles.strong.copyWith(fontSize: 24, height: 1.25),
              ),
              Text(
                'Le parole compaiono qui appena parte un canto.',
                textAlign: TextAlign.center,
                style: TextStyles.body.copyWith(color: context.colors.muted),
              ),
            ],
          ),
        ),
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
    return Panel(
      radius: 22,
      padding: const EdgeInsets.all(8),
      child: Row(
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
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                'Dimensione del testo',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ),
          ),
        ],
      ),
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
        radius: Metrics.blockRadius,
        semanticLabel: label,
        builder: (context, state) => AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          scale: state.pressed ? 0.95 : 1,
          child: Surface(
            color: colors.card,
            radius: Metrics.blockRadius,
            constraints: BoxConstraints.tight(const Size(56, 52)),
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
