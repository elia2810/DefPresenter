import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';

/// Campo di ricerca. Va dentro un [Material], per esempio un `Panel`.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.height = 52,
  });

  final String hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return Container(
      height: shape(height, shape.control),
      padding: EdgeInsets.symmetric(horizontal: shape(16, 9)),
      decoration: BoxDecoration(
        color: colors.field,
        borderRadius: BorderRadius.circular(shape.field),
        border: shape.isDesk ? Border.all(color: colors.line) : null,
      ),
      child: Row(
        spacing: shape(12, 8),
        children: [
          AppIcon(IconPaths.search, color: shape(colors.ink, colors.muted)),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: TextStyles.body.copyWith(color: colors.ink),
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: TextStyles.body.copyWith(color: colors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
