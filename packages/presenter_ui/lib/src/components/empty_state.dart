import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'app_icon.dart';

/// Un pannello ancora vuoto: dice cosa manca e come cominciare.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.actions,
    this.note,
  });

  final String icon;
  final String title;
  final String text;
  final List<Widget> actions;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                icon,
                size: 64,
                strokeWidth: 1.2,
                color: colors.highlight,
              ),
              const SizedBox(height: 22),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyles.title,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyles.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 26),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: actions,
              ),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(
                    note!,
                    textAlign: TextAlign.center,
                    style: TextStyles.small.copyWith(color: colors.muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
