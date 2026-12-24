import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/importer.dart';

/// Importa i file e le cartelle trascinati sulla finestra.
class DropArea extends ConsumerStatefulWidget {
  const DropArea({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DropArea> createState() => _DropAreaState();
}

class _DropAreaState extends ConsumerState<DropArea> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => DropTarget(
    // Un'importazione alla volta.
    enable: ref.watch(importerProvider.select((step) => step == null)),
    onDragEntered: (_) => setState(() => _over = true),
    onDragExited: (_) => setState(() => _over = false),
    onDragDone: (details) => unawaited(
      ref.read(importerProvider.notifier).start([
        for (final file in details.files) file.path,
      ]),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_over)
          ModalLayer(
            label: 'Lascia qui i file',
            maxWidth: 420,
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Lascia qui i file', style: TextStyles.title),
                  const SizedBox(height: 6),
                  Text(
                    'Canti, cartelle o Bibbie: il formato si riconosce da solo.',
                    textAlign: TextAlign.center,
                    style: TextStyles.body.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
