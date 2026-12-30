import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import '../theme/verse_kind.dart';
import 'app_field.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'popover.dart';
import 'pressable.dart';

/// Un quadratino con il colore di una parte del canto.
class VerseMark extends StatelessWidget {
  const VerseMark(this.kind, {super.key});

  final VerseKind? kind;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.verseMark(kind),
      borderRadius: BorderRadius.circular(context.shape(6, 5, 0)),
    ),
    child: SizedBox.square(dimension: context.shape(12, 9)),
  );
}

/// Pulsante con il colore di una parte del canto.
class VerseButton extends StatelessWidget {
  const VerseButton({
    super.key,
    required this.label,
    required this.kind,
    this.semanticLabel,
    this.opens = false,
    required this.onTap,
  });

  final String label;

  /// Senza, il colore è neutro.
  final VerseKind? kind;
  final String? semanticLabel;

  /// Apre un menu: ha la freccetta e riempie la larghezza.
  final bool opens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final ink = kind == null ? colors.ink : colors.verseMark(kind);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyles.strong.copyWith(color: ink),
    );
    return Pressable(
      onTap: onTap,
      radius: shape.small,
      semanticLabel: semanticLabel,
      builder: (context, state) => Surface(
        color: colors.verse(kind, hovered: state.hovered),
        radius: shape.small,
        padding: EdgeInsets.symmetric(horizontal: shape(14, 10)),
        constraints: BoxConstraints(
          minHeight: shape.control,
          maxHeight: shape.control,
        ),
        child: Row(
          mainAxisSize: opens ? MainAxisSize.max : MainAxisSize.min,
          spacing: 6,
          children: [
            if (opens) Expanded(child: text) else Flexible(child: text),
            if (opens)
              AppIcon(
                IconPaths.chevronDown,
                size: 16,
                strokeWidth: 2.4,
                color: ink,
              ),
          ],
        ),
      ),
    );
  }
}

/// Dice che cos'è una parte del canto. Cliccandola si cambia, anche con un nome
/// a piacere.
class VerseTag extends StatelessWidget {
  const VerseTag({
    super.key,
    required this.label,
    required this.kind,
    this.name = '',
    required this.onKind,
    required this.onName,
  });

  /// Come si chiama adesso, con il numero.
  final String label;
  final VerseKind? kind;

  /// Il nome a piacere, se c'è.
  final String name;
  final ValueChanged<VerseKind> onKind;
  final ValueChanged<String> onName;

  @override
  Widget build(BuildContext context) => Popover(
    width: context.shape(260, 210),
    anchor: (context, open) => VerseButton(
      label: label,
      kind: kind,
      semanticLabel: '$label, cambia che cos’è',
      opens: true,
      onTap: open,
    ),
    content: (context, close) => MenuList(
      children: [
        for (final option in VerseKind.values)
          MenuRow(
            leading: VerseMark(option),
            label: option.label,
            selected: option == kind,
            trailing: option == kind
                ? AppIcon(IconPaths.check, color: context.colors.ink)
                : null,
            onTap: () {
              close();
              onKind(option);
            },
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.shape(6, 4),
            context.shape(6, 6),
            context.shape(6, 4),
            context.shape(6, 4),
          ),
          child: _OwnName(
            name: kind == null ? name : '',
            onChanged: onName,
            onDone: close,
          ),
        ),
      ],
    ),
  );
}

class _OwnName extends StatefulWidget {
  const _OwnName({
    required this.name,
    required this.onChanged,
    required this.onDone,
  });

  final String name;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;

  @override
  State<_OwnName> createState() => _OwnNameState();
}

class _OwnNameState extends State<_OwnName> {
  late final _text = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppField(
    label: 'Un altro nome',
    controller: _text,
    onChanged: widget.onChanged,
    onSubmitted: (_) => widget.onDone(),
  );
}
