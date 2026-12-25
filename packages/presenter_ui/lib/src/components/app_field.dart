import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';
import '../theme/theme.dart';

/// Un campo da compilare, con il nome sopra. Va dentro un `Panel`.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.expands = false,
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  /// Più righe, fino a riempire l'altezza disponibile.
  final bool expands;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Metrics.rowRadius),
      borderSide: BorderSide(color: color, width: 2),
    );
    final none = border(colors.card.withValues(alpha: 0));
    final field = MergeSemantics(
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          expands: expands,
          maxLines: expands ? null : 1,
          keyboardType: expands ? TextInputType.multiline : null,
          textAlignVertical: expands ? TextAlignVertical.top : null,
          style: TextStyles.body.copyWith(
            color: colors.ink,
            height: expands ? 1.6 : null,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.card,
            hoverColor: colors.card,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: expands ? 14 : 12,
            ),
            hintText: hint,
            hintStyle: TextStyles.body.copyWith(
              color: colors.muted,
              height: expands ? 1.6 : null,
            ),
            border: none,
            enabledBorder: none,
            focusedBorder: border(colors.accent),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expands ? MainAxisSize.max : MainAxisSize.min,
      spacing: 6,
      children: [
        ExcludeSemantics(child: Text(label, style: TextStyles.label)),
        if (expands) Expanded(child: field) else field,
      ],
    );
  }
}
