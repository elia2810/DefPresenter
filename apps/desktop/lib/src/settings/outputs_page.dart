import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/look.dart';
import '../state/output.dart';
import '../state/outputs.dart';
import '../state/projection.dart';
import '../state/projector.dart';
import '../state/remote.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import '../state/web_output.dart';
import '../themes/theme_gallery.dart';
import '../widgets/panel_header.dart';
import 'page_body.dart';
import 'screens.dart';

/// Tutti i posti dove si vedono le slide: l'elenco a sinistra e, accanto, ciò
/// che si può scegliere di uno.
class OutputsPage extends ConsumerWidget {
  const OutputsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(shownOutputProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 560;
        // Con i riquadri a filo il fondo è già quello della sezione.
        Widget pane(Widget child) =>
            context.shape.isFlat ? child : Panel(child: child);
        final list = pane(_List(shown: shown.output.id));
        final detail = pane(_Detail(shown, key: ValueKey(shown.output.id)));
        return narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 180, child: list),
                  const _Seam(vertical: false),
                  Expanded(child: detail),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: (constraints.maxWidth * 0.28).clamp(190, 250),
                    child: list,
                  ),
                  const _Seam(),
                  Expanded(child: detail),
                ],
              );
      },
    );
  }
}

class _Seam extends StatelessWidget {
  const _Seam({this.vertical = true});

  final bool vertical;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.page,
    child: SizedBox(
      width: vertical ? Splitter.thicknessOf(context.shape) : null,
      height: vertical ? null : Splitter.thicknessOf(context.shape),
    ),
  );
}

class _List extends ConsumerWidget {
  const _List({required this.shown});

  final String shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outputs = ref.watch(outputsProvider);
    Widget row(OutputNow now) => ListRow(
      key: ValueKey(now.output.id),
      twoLines: true,
      title: now.output.name,
      subtitle: now.place,
      marks: [if (now.live) const LiveDot(label: 'Collegato')],
      selected: now.output.id == shown,
      onTap: () => ref.read(openOutputProvider.notifier).open(now.output.id),
    );
    final mirrors = outputs.where((o) => o.isMirror).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskBar(
          title: 'Output',
          actions: [
            NumberButton(
              label: 'Aggiungi',
              onTap: ref.read(addOutputProvider.notifier).open,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              for (final now in outputs)
                if (!now.isMirror) row(now),
              if (mirrors.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.shape(18, 18, 12),
                    14,
                    12,
                    4,
                  ),
                  child: Text(
                    'Telefoni e tablet',
                    style: TextStyles.small.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ),
              for (final now in mirrors) row(now),
            ],
          ),
        ),
      ],
    );
  }
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail(this.now, {super.key});

  final OutputNow now;

  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> {
  /// L'anteprima mostra un versetto invece di un canto.
  bool _verse = false;

  Output get _output => widget.now.output;
  OutputActions get _actions => ref.read(outputActionsProvider);

  void _change(Output output) => _actions.save(output);

  @override
  Widget build(BuildContext context) {
    final output = _output;
    final settings = ref.watch(settingsProvider);
    final shown = shownBy(settings, output);
    final mirror = output.kind == OutputKind.mirror;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bar(context, output, mirror: mirror),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 20,
                  children: [
                    _place(context, settings, output, shown),
                    if (output.follow == null) ...[
                      _themes(context, settings, output),
                      SwitchSetting(
                        title:
                            'Se un canto o la sua categoria ha un aspetto suo, '
                            'usa quello',
                        detail:
                            'Spento, qui si vede sempre il tema scelto sopra',
                        value: output.own,
                        onChanged: (own) => _change(output.copyWith(own: own)),
                      ),
                    ],
                    _Group(
                      'Quando non presenti nulla',
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SegmentedSelector(
                          options: {
                            for (final rest in OutputRest.of(output.kind))
                              rest: rest.label,
                          },
                          value: output.rest,
                          onChanged: (rest) =>
                              _change(output.copyWith(rest: rest)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(
    BuildContext context,
    Output output, {
    required bool mirror,
  }) => ColoredBox(
    color: context.shape.isFlat ? context.colors.card : context.colors.panel,
    child: SizedBox(
      height: DeskBar.heightOf(context.shape),
      child: Panel(
        radius: 0,
        padding: EdgeInsets.symmetric(horizontal: context.shape(12, 10, 6)),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: _Name(
                    value: output.name,
                    onChanged: (name) => _change(output.copyWith(name: name)),
                  ),
                ),
              ),
            ),
            if (!mirror) ...[
              ExcludeSemantics(child: Text(output.on ? 'Acceso' : 'Spento')),
              AppSwitch(
                value: output.on,
                semanticLabel: '${output.name} acceso',
                onChanged: (on) => _change(output.copyWith(on: on)),
              ),
            ],
            if (!output.isMain && widget.now.saved)
              ConfirmButton(
                anchor: (context, open) => NumberButton(
                  icon: IconPaths.delete,
                  semanticLabel: mirror
                      ? 'Dimentica le scelte per ${output.name}'
                      : 'Elimina ${output.name}',
                  onTap: open,
                ),
                confirmation: Confirmation(
                  title: mirror
                      ? 'Dimenticare queste scelte?'
                      : 'Eliminare questo output?',
                  detail: mirror
                      ? 'Mostrerà le stesse cose dello schermo principale.'
                      : 'Lì non si vedranno più le slide.',
                  action: mirror ? 'Dimentica' : 'Elimina',
                ),
                onConfirmed: () => _actions.remove(output),
              ),
          ],
        ),
      ),
    ),
  );

  /// L'anteprima, e dove si vede.
  Widget _place(
    BuildContext context,
    AppSettings settings,
    Output output,
    Output shown,
  ) {
    final content = _verse ? SlideContent.verseSample : SlideContent.sample;
    final theme = themeOf(
      settings,
      _verse ? shown.bible : shown.songs,
      bible: _verse,
    );
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ThemePreview(
          ClearGround(
            child: SlideView(
              content,
              theme: theme,
              transparent: output.kind.isDrawn,
            ),
          ),
        ),
        SegmentedSelector(
          expand: true,
          options: const {false: 'Canto', true: 'Bibbia'},
          value: _verse,
          onChanged: (verse) => setState(() => _verse = verse),
        ),
      ],
    );
    final place = _Group('Dove si vede', switch (output.kind) {
      OutputKind.mirror => _MirrorPlace(widget.now),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          // Quello principale è sempre uno schermo: l'anteprima fa vedere lui.
          if (!output.isMain)
            SegmentedSelector(
              expand: true,
              options: const {
                OutputKind.screen: 'Schermo',
                OutputKind.web: 'Pagina web',
                OutputKind.ndi: 'NDI®',
              },
              value: output.kind,
              onChanged: (kind) => _actions.changeKind(output, kind),
            ),
          switch (output.kind) {
            OutputKind.web => _WebPlace(output),
            OutputKind.ndi => _NdiPlace(output),
            _ => _ScreenPlace(output),
          },
        ],
      ),
    });
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 520
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: 280, child: preview),
                ),
                place,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [
                SizedBox(
                  width: (constraints.maxWidth * 0.4).clamp(200, 300),
                  child: preview,
                ),
                Expanded(child: place),
              ],
            ),
    );
  }

  Widget _themes(BuildContext context, AppSettings settings, Output output) =>
      CardGrid(
        minWidth: 230,
        children: [
          for (final bible in [false, true])
            _Group(
              bible ? 'Tema della Bibbia' : 'Tema dei canti',
              _ThemeChoice(
                theme: themeOf(
                  settings,
                  bible ? output.bible : output.songs,
                  bible: bible,
                ),
                bible: bible,
                onChange: () => ref
                    .read(themeTargetProvider.notifier)
                    .open(OutputThemeTarget(output, bible: bible)),
              ),
            ),
        ],
      );
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.child);

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(title, style: TextStyles.medium),
      child,
    ],
  );
}

/// Il nome dell'output. Si salva uscendo dal campo, non a ogni lettera.
class _Name extends StatefulWidget {
  const _Name({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode(debugLabel: 'Nome dell’output');

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus || !mounted) return;
      final name = _text.text.trim();
      if (name.isEmpty) {
        _text.text = widget.value;
      } else if (name != widget.value) {
        widget.onChanged(name);
      }
    });
  }

  @override
  void didUpdateWidget(_Name old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _text.text != widget.value) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppField(
    label: 'Nome dell’output',
    showLabel: false,
    controller: _text,
    focusNode: _focus,
    onSubmitted: (_) => _focus.unfocus(),
  );
}

class _ScreenPlace extends ConsumerWidget {
  const _ScreenPlace(this.output);

  final Output output;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final projector = ref.watch(projectorProvider).value;
    final screens = projector?.screens ?? const <ScreenItem>[];
    final notice = screenNotice(output, projector);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (i, screen) in screens.indexed)
          () {
            final other = settings.outputs
                .where(
                  (o) =>
                      o.id != output.id &&
                      o.on &&
                      o.kind == OutputKind.screen &&
                      o.screen == screen.id,
                )
                .firstOrNull;
            final free = !screen.control && other == null;
            return Opacity(
              opacity: free ? 1 : 0.55,
              child: ListRow(
                leading: Text('${i + 1}'),
                twoLines: true,
                title: screen.control
                    ? 'Schermo del PC'
                    : screen.name.isEmpty
                    ? 'Schermo ${i + 1}'
                    : screen.name,
                subtitle: screen.control
                    ? 'Qui c’è la regia'
                    : [
                        '${screen.width} × ${screen.height}',
                        if (other != null) 'lo usa ${other.name}',
                      ].join(', '),
                selected: screen.id == output.screen,
                onTap: free
                    ? () => ref
                          .read(outputActionsProvider)
                          .save(
                            output.copyWith(
                              on: true,
                              screen: screen.id,
                              screenName: screen.name,
                            ),
                          )
                    : null,
              ),
            );
          }(),
        if (notice case (final title, final detail))
          InfoRow(title: title, detail: detail),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(
            label: 'Mostra i numeri sugli schermi',
            onTap: ref.read(engineProvider).showScreenNumbers,
          ),
        ),
      ],
    );
  }
}

/// In rete con NDI. Il nome, il marchio e il collegamento a ndi.video sono come
/// li chiede la sua licenza (decisione 006).
class _NdiPlace extends ConsumerWidget {
  const _NdiPlace(this.output);

  final Output output;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(ndiProvider).value;
    final open = ref.read(openSystemPageProvider);
    final muted = TextStyles.small.copyWith(color: context.colors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (status != null && !status.installed)
          Notice(
            title: 'Manca NDI su questo PC',
            detail:
                'Serve il suo programma gratuito, «NDI Runtime». Lo scarichi dal '
                'sito di NDI: appena è installato le slide partono da sole.',
            actions: [
              AppButton(
                label: 'Scarica NDI Runtime',
                primary: true,
                onTap: () => open(SystemPage.ndiRuntime),
              ),
            ],
          )
        else
          InfoRow(
            title: ndiName(output),
            detail: 'Il nome da cercare, dopo quello di questo PC',
          ),
        Text(
          'In OBS serve il plugin DistroAV: poi aggiungi una sorgente NDI e scegli '
          'questo nome. Dove il tema è trasparente si vede la telecamera. Gli '
          'sfondi animati restano fermi e i video non si vedono.',
          style: muted,
        ),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('NDI® è un marchio registrato di Vizrt NDI AB.', style: muted),
            AppButton(
              label: 'ndi.video',
              compact: true,
              onTap: () => open(SystemPage.ndiSite),
            ),
          ],
        ),
      ],
    );
  }
}

class _WebPlace extends ConsumerWidget {
  const _WebPlace(this.output);

  final Output output;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = ref.watch(webAddressProvider(output.key));
    final lan = ref.watch(webLanAddressProvider(output.key));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (here == null)
          const InfoRow(
            title: 'La pagina web non parte',
            detail: 'Non c’è una porta libera su questo PC.',
          )
        else
          _Address('Da questo PC', here),
        if (lan != null) _Address('Da un altro PC della rete', lan),
        Text(
          'In OBS aggiungi una sorgente Browser con questo indirizzo, 1920 × '
          '1080. Dove il tema è trasparente si vede la telecamera. Gli sfondi '
          'animati restano fermi e i video non si vedono.'
          '${lan == null ? ' Per usarla da un altro PC consenti il '
                    'collegamento in «Telefoni».' : ''}',
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
      ],
    );
  }
}

class _Address extends StatefulWidget {
  const _Address(this.title, this.address);

  final String title;
  final String address;

  @override
  State<_Address> createState() => _AddressState();
}

class _AddressState extends State<_Address> {
  bool _copied = false;
  Timer? _back;

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.address)));
    _back?.cancel();
    setState(() => _copied = true);
    _back = Timer(
      const Duration(seconds: 2),
      () => setState(() => _copied = false),
    );
  }

  @override
  Widget build(BuildContext context) => InfoRow(
    title: widget.title,
    detail: widget.address,
    trailing: [
      NumberButton(
        label: _copied ? 'Copiato' : 'Copia',
        semanticLabel: 'Copia l’indirizzo: ${widget.title}',
        raised: true,
        onTap: _copy,
      ),
    ],
  );
}

class _MirrorPlace extends ConsumerWidget {
  const _MirrorPlace(this.now);

  final OutputNow now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final output = now.output;
    final settings = ref.watch(settingsProvider);
    // Una diretta è trasparente: su un tablet non avrebbe senso.
    final screens = settings.outputs.where((o) => o.kind == OutputKind.screen);
    String label(Output output) => 'Lo stesso di ${output.name}';
    const own = 'Temi scelti per lui';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        InfoRow(
          leading: AppIcon(
            now.tablet ? IconPaths.tablet : IconPaths.phone,
            strokeWidth: 1.8,
          ),
          title: output.name,
          detail: now.live
              ? 'Collegato, in modalità Specchio'
              : 'Scollegato. Quando torna ritrova le sue scelte',
        ),
        Setting(
          'Mostra',
          MenuButton<String?>(
            width: 260,
            label: output.follow == null
                ? own
                : label(settings.output(output.follow)),
            value: output.follow,
            onSelected: (id) => ref
                .read(outputActionsProvider)
                .save(output.copyWith(follow: () => id)),
            options: [
              for (final screen in screens)
                MenuOption(value: screen.id, label: label(screen)),
              const MenuOption(value: null, label: own),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeChoice extends ConsumerWidget {
  const _ThemeChoice({
    required this.theme,
    required this.bible,
    required this.onChange,
  });

  final SlideTheme theme;
  final bool bible;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final kind = bible ? 'della Bibbia' : 'dei canti';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(context.shape.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 104,
              child: ThemePreview.of(
                theme,
                content: bible ? SlideContent.verseSample : SlideContent.sample,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(
                    theme.name.isEmpty ? 'Senza nome' : theme.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.medium,
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      NumberButton(
                        label: 'Cambia',
                        semanticLabel: 'Cambia il tema $kind',
                        raised: true,
                        onTap: onChange,
                      ),
                      NumberButton(
                        label: 'Modifica',
                        semanticLabel: 'Modifica il tema $kind',
                        raised: true,
                        onTap: () =>
                            ref.read(themeEditorProvider.notifier).show(theme),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La stessa slide su ogni output a cui arriva davvero.
class OutputsNow extends ConsumerWidget {
  const OutputsNow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outputs = ref.watch(outputsProvider).where((o) => o.live).toList();
    final settings = ref.watch(settingsProvider);
    final live = ref.watch(liveProvider);
    final black = ref.watch(blackProvider);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DeskBar(title: 'Adesso su ogni output'),
          Expanded(
            child: outputs.isEmpty
                ? const EmptyMessage(
                    'Le slide non arrivano ancora da nessuna '
                    'parte.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: outputs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _row(
                      context,
                      outputs[i],
                      settings: settings,
                      live: live,
                      black: black,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    OutputNow now, {
    required AppSettings settings,
    required LiveContent? live,
    required bool black,
  }) {
    final output = shownBy(settings, now.output);
    final idle = output.idleOf(settings.idle);
    return Row(
      spacing: 10,
      children: [
        SizedBox(
          width: 116,
          child: ExcludeSemantics(
            child: ThemePreview(
              live == null && idle.free
                  ? const FreeScreen()
                  : ClearGround(
                      child: SlideView(
                        live.content,
                        black: black,
                        theme: themeOn(settings, output, live),
                        idle: idle,
                        transparent: output.kind.isDrawn,
                      ),
                    ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                now.output.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.medium,
              ),
              Text(
                now.place,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La finestra per aggiungere un output.
enum AddOutputStep { choose, phone }

final addOutputProvider = NotifierProvider<AddOutput, AddOutputStep?>(
  AddOutput.new,
);

class AddOutput extends Notifier<AddOutputStep?> {
  @override
  AddOutputStep? build() => null;

  void open() => state = AddOutputStep.choose;
  void phone() => state = AddOutputStep.phone;
  void close() => state = null;
}

class AddOutputDialog extends ConsumerWidget {
  const AddOutputDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(addOutputProvider);
    if (step == null) return const SizedBox();
    final close = ref.read(addOutputProvider.notifier).close;
    return ModalLayer(
      label: 'Aggiungi un output',
      maxWidth: 520,
      onDismiss: close,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.shape(24, 18)),
        child: switch (step) {
          AddOutputStep.choose => _choose(context, ref, close),
          AddOutputStep.phone => _PhoneSteps(close: close),
        },
      ),
    );
  }

  Widget _choose(BuildContext context, WidgetRef ref, VoidCallback close) {
    final actions = ref.read(outputActionsProvider);
    void add(OutputKind kind) {
      close();
      actions.add(kind);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text('Dove vuoi far vedere le slide?', style: TextStyles.title),
        if (!actions.canAdd)
          const InfoRow(
            title: 'Ci sono già tanti output',
            detail: 'Eliminane uno prima di aggiungerne un altro.',
          )
        else ...[
          MenuRow(
            leading: const AppIcon(IconPaths.projector, strokeWidth: 1.8),
            label: 'Su un altro schermo collegato al PC',
            detail: 'Una TV, un proiettore o un monitor per il palco',
            onTap: () => add(OutputKind.screen),
          ),
          MenuRow(
            leading: const AppIcon(IconPaths.web, strokeWidth: 1.8),
            label: 'In una pagina web',
            detail: 'Per la diretta con OBS e programmi simili',
            onTap: () => add(OutputKind.web),
          ),
          MenuRow(
            leading: const AppIcon(IconPaths.web, strokeWidth: 1.8),
            label: 'In rete con NDI®',
            detail: 'Per OBS e i mixer video che lo usano',
            onTap: () => add(OutputKind.ndi),
          ),
        ],
        MenuRow(
          leading: const AppIcon(IconPaths.devices, strokeWidth: 1.8),
          label: 'Su un telefono o un tablet',
          detail: 'Con l’app Android, sulla stessa rete',
          onTap: ref.read(addOutputProvider.notifier).phone,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(label: 'Annulla', onTap: close),
        ),
      ],
    );
  }
}

class _PhoneSteps extends ConsumerWidget {
  const _PhoneSteps({required this.close});

  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider.select((s) => s.remoteOn));
    final remote = ref.watch(remoteProvider).value;
    final address = remote?.networks
        .where((n) => n.id == remote.networkId)
        .firstOrNull
        ?.address;
    final qr = remote?.qr ?? const <bool>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Text('Su un telefono o un tablet', style: TextStyles.title),
        if (!on)
          InfoRow(
            title: 'I telefoni non si possono ancora collegare',
            detail: 'Windows può chiederti il permesso: premi Consenti.',
            stackBelow: 420,
            trailing: [
              AppButton(
                label: 'Consenti',
                primary: true,
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(remoteOn: true)),
              ),
            ],
          )
        else
          Row(
            spacing: 18,
            children: [
              if (qr.isNotEmpty)
                QrView(dark: qr, semanticLabel: 'QR per collegare un telefono'),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    const Text(
                      '1. Apri DefPresenter sul telefono o sul '
                      'tablet',
                    ),
                    Text(
                      '2. Inquadra il QR'
                      '${address == null ? '' : ', o scrivi $address'}',
                    ),
                    const Text('3. Scegli Specchio'),
                    Text(
                      'Compare nell’elenco da solo. Il codice per comandare '
                      'non serve.',
                      style: TextStyles.small.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(label: 'Fatto', primary: on, onTap: close),
        ),
      ],
    );
  }
}
