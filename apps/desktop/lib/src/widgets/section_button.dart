import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/navigation.dart';

/// Pulsante ai lati della finestra che porta a un'altra sezione.
class SectionButton extends ConsumerWidget {
  const SectionButton({
    super.key,
    required this.layout,
    required this.left,
    required this.target,
    required this.icon,
    required this.label,
  });

  final DesktopLayout layout;
  final bool left;
  final Section target;
  final String icon;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Positioned(
    left: left ? 16 : null,
    right: left ? null : 16,
    top: layout.narrow ? null : 0,
    bottom: layout.narrow ? 16 : 0,
    child: Center(
      child: SideButton(
        icon: icon,
        semanticLabel: label,
        onTap: () => ref.read(sectionProvider.notifier).goTo(target),
      ),
    ),
  );
}
