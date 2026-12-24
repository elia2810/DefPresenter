import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';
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
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(Metrics.fieldRadius),
      ),
      child: Row(
        spacing: 12,
        children: [
          AppIcon(IconPaths.search, color: colors.ink),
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
