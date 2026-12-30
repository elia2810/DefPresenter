import 'package:material_ui/material_ui.dart';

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
    this.onSubmitted,
    this.expands = false,
    this.grows = false,
    this.showLabel = true,
    this.large = false,
    this.keyboardType,
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  final ValueChanged<String>? onSubmitted;

  /// Più righe, fino a riempire l'altezza disponibile.
  final bool expands;

  /// Più righe, alto quanto il testo.
  final bool grows;

  /// Con `false` il nome lo dicono solo i lettori di schermo.
  final bool showLabel;

  /// Alto e con il testo grande, per il telefono.
  final bool large;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(shape.input),
      borderSide: BorderSide(color: color, width: shape(2, 1)),
    );
    final size = large ? 20.0 : null;
    final many = expands || grows;
    final none = border(
      shape(
        colors.card.withValues(alpha: 0),
        colors.card.withValues(alpha: 0),
        colors.line,
      ),
    );
    final field = MergeSemantics(
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          expands: expands,
          minLines: grows ? 2 : null,
          maxLines: many ? null : 1,
          keyboardType: many ? TextInputType.multiline : keyboardType,
          textAlignVertical: expands ? TextAlignVertical.top : null,
          style: TextStyles.body.copyWith(
            color: colors.ink,
            fontSize: size,
            height: many ? 1.6 : null,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.field,
            hoverColor: colors.field,
            contentPadding: EdgeInsets.symmetric(
              horizontal: shape(20, 13, 9),
              vertical: many || large ? shape(14, 9) : shape(12, 6),
            ),
            hintText: hint,
            hintStyle: TextStyles.body.copyWith(
              color: colors.muted,
              fontSize: size,
              height: many ? 1.6 : null,
            ),
            border: none,
            enabledBorder: none,
            focusedBorder: border(colors.live),
          ),
        ),
      ),
    );
    if (!showLabel) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expands ? MainAxisSize.max : MainAxisSize.min,
      spacing: 6,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: large ? TextStyles.medium : TextStyles.label,
          ),
        ),
        if (expands) Expanded(child: field) else field,
      ],
    );
  }
}
