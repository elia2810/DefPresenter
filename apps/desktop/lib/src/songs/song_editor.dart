import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../state/editor.dart';
import '../state/look.dart';
import '../text.dart';

/// La scrittura di un canto: a sinistra il testo, a destra le slide che ne
/// vengono fuori. In una finestra piccola c'è solo il testo.
class SongEditorPanels extends ConsumerStatefulWidget {
  const SongEditorPanels({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  ConsumerState<SongEditorPanels> createState() => _SongEditorPanelsState();
}

class _SongEditorPanelsState extends ConsumerState<SongEditorPanels> {
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _text = TextEditingController();
  final _titleFocus = FocusNode(debugLabel: 'Titolo');
  List<SlideData> _slides = const [];
  bool _saving = false;

  /// Resta visibile mentre i pannelli si chiudono.
  SongDraft? _draft;

  @override
  void initState() {
    super.initState();
    _text.addListener(_split);
    ref.listenManual(editorProvider, (before, draft) {
      if (draft == null) return;
      setState(() => _draft = draft);
      if (draft.session == before?.session) return;
      _title.text = draft.title;
      _author.text = draft.author;
      _text.text = draft.text;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocus.requestFocus();
      });
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _text.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _split() {
    final slides = ref.read(engineProvider).splitText(_text.text);
    setState(() => _slides = slides);
  }

  bool get _changed =>
      _title.text != _draft?.title ||
      _author.text != _draft?.author ||
      _text.text != _draft?.text;

  Future<void> _save() async {
    setState(() => _saving = true);
    await ref
        .read(editorProvider.notifier)
        .save(title: _title.text, author: _author.text, text: _text.text);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final editing = ref.watch(editorProvider) != null;
    final layout = widget.layout;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MovingPanel(
          rect: layout.editor,
          visible: editing,
          hiddenScale: 0.86,
          child: Panel(child: _draft == null ? const SizedBox() : _form()),
        ),
        MovingPanel(
          // Senza posto resta nascosta, sopra a chi scrive.
          rect: layout.preview ?? layout.editor,
          visible: editing && layout.preview != null,
          hiddenScale: 0.86,
          child: Panel(child: _Preview(_slides)),
        ),
      ],
    );
  }

  Widget _form() {
    final desk = context.shape.isDesk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desk) _header(),
        Expanded(
          child: Padding(
            padding: EdgeInsets.all(desk ? 12 : 24),
            child: _fields(header: !desk),
          ),
        ),
      ],
    );
  }

  /// Il titolo, con i pulsanti per salvare o lasciar perdere.
  Widget _header() => ListenableBuilder(
    listenable: Listenable.merge([_title, _author, _text]),
    builder: (context, _) {
      final title = _draft?.id == null ? 'Nuovo canto' : 'Modifica canto';
      final buttons = [
        _cancelButton(),
        AppButton(
          label: 'Salva',
          primary: true,
          onTap: _saving || _title.text.trim().isEmpty ? null : _save,
        ),
      ];
      if (context.shape.isDesk) return DeskBar(title: title, actions: buttons);
      return Row(
        spacing: 8,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: TextStyles.title),
            ),
          ),
          ...buttons,
        ],
      );
    },
  );

  Widget _fields({required bool header}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.shape(14, 10),
    children: [
      if (header) _header(),
      LayoutBuilder(
        builder: (context, constraints) {
          final title = AppField(
            label: 'Titolo',
            controller: _title,
            focusNode: _titleFocus,
          );
          final author = AppField(
            label: 'Autore',
            hint: 'Facoltativo',
            controller: _author,
          );
          return constraints.maxWidth < 392
              ? Column(spacing: 12, children: [title, author])
              : Row(
                  spacing: 12,
                  children: [
                    Expanded(flex: 3, child: title),
                    Expanded(flex: 2, child: author),
                  ],
                );
        },
      ),
      Expanded(
        child: AppField(
          label: 'Testo',
          hint: 'Scrivi o incolla qui tutto il canto',
          controller: _text,
          expands: true,
        ),
      ),
      Text(
        'Una riga vuota crea una nuova slide. Una riga come [Ritornello] le '
        'dà il nome e non viene proiettata.',
        style: TextStyles.small.copyWith(color: context.colors.muted),
      ),
    ],
  );

  /// Chiede conferma solo se si perderebbe qualcosa.
  Widget _cancelButton() {
    final close = ref.read(editorProvider.notifier).close;
    if (!_changed) return AppButton(label: 'Annulla', onTap: close);
    return ConfirmButton(
      confirmation: const Confirmation(
        title: 'Buttare le modifiche?',
        action: 'Butta',
      ),
      onConfirmed: close,
      anchor: (context, open) => AppButton(label: 'Annulla', onTap: open),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.slides);

  final List<SlideData> slides;

  @override
  Widget build(BuildContext context) {
    final shape = context.shape;
    final count = slides.isEmpty
        ? 'Ancora nessuna slide'
        : '${formatCount(slides.length)} slide';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shape.isDesk)
          DeskBar(title: count)
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
            child: Text(count, style: TextStyles.strong.copyWith(fontSize: 18)),
          ),
        Expanded(
          child: ListView.separated(
            padding: shape(
              const EdgeInsets.fromLTRB(20, 4, 20, 20),
              const EdgeInsets.all(12),
            ),
            itemCount: slides.length,
            separatorBuilder: (_, _) => SizedBox(height: shape(16, 10)),
            itemBuilder: (context, i) => _PreviewSlide(slides[i]),
          ),
        ),
      ],
    );
  }
}

class _PreviewSlide extends ConsumerWidget {
  const _PreviewSlide(this.slide);

  final SlideData slide;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _slide(context, ref.watch(songStyleProvider));

  Widget _slide(BuildContext context, SlideStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(context.shape(12, 0)),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: SlideView(text: slide.text, style: style),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                slide.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.label,
              ),
            ),
            if (SlideLayout.of(slide.text, style: style).isSmall)
              Text(
                'Testo piccolo, meglio dividerla',
                style: TextStyles.small.copyWith(
                  color: context.colors.highlight,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
