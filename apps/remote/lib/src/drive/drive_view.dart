import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/drive.dart';
import 'dock.dart';
import 'lists.dart';
import 'open_view.dart';

/// Scegliere canti e versetti e cambiare le slide.
class DriveView extends ConsumerWidget {
  const DriveView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = FormFactor.of(context);
    final open = ref.watch(openItemProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: form.gap,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: form.side),
            child: form.isPhone
                ? PageSlide(
                    index: open == null ? 0 : 1,
                    pages: const [Lists(), OpenView()],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 28,
                    children: [
                      SizedBox(width: form.listWidth, child: const Lists()),
                      const Expanded(child: OpenView()),
                    ],
                  ),
          ),
        ),
        // Mentre si cerca la tastiera lascia poco posto.
        if (MediaQuery.viewInsetsOf(context).bottom == 0)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: form.isPhone ? 12 : form.side,
            ),
            child: const Dock(),
          ),
      ],
    );
  }
}
