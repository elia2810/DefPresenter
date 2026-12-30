import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/mode.dart';
import '../state/navigation.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import '../themes/simple_themes.dart';
import 'idle_page.dart';
import 'library_page.dart';
import 'outputs_page.dart';
import 'page_body.dart';
import 'remote_page.dart';
import 'screen_page.dart';

/// Le impostazioni. Con lo stile Metro i nomi delle pagine stanno in alto, sotto a
/// quelli delle sezioni: qui c'è solo la pagina aperta.
class SettingsSection extends ConsumerWidget {
  const SettingsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flat = context.shape.isFlat;
    final current = ref
        .watch(settingsPageProvider)
        .inMode(context.shape.look.mode);
    // Gli output hanno un elenco loro, e usano tutto il posto.
    final whole = current == SettingsPage.outputs;
    final content = switch (current) {
      SettingsPage.appearance => const _Appearance(),
      SettingsPage.library => const LibraryPage(),
      SettingsPage.screen => const ScreenPage(),
      SettingsPage.outputs => const OutputsPage(),
      SettingsPage.themes => const SimpleThemesPage(),
      SettingsPage.idle => const IdlePage(),
      SettingsPage.remote => const RemotePage(),
    };
    final page = RiseIn(
      key: ValueKey(current),
      child: whole
          ? content
          : SingleChildScrollView(
              padding: context.shape(
                const EdgeInsets.only(bottom: 12),
                const EdgeInsets.only(bottom: 10),
                const EdgeInsets.all(18),
              ),
              child: Align(
                alignment: Alignment.topLeft,
                // Più larghe, nome e comando finirebbero troppo lontani.
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: context.shape(980, 1040, 760),
                  ),
                  child: content,
                ),
              ),
            ),
    );
    return Stack(
      children: [
        MovingPanel(
          rect: layout.settings,
          child: flat
              ? Panel(child: _flat(context, current, page))
              : PageArea(child: page),
        ),
      ],
    );
  }

  Widget _flat(BuildContext context, SettingsPage current, Widget page) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DeskBar(title: 'Impostazioni'),
            Expanded(child: SingleChildScrollView(child: _Nav(current))),
          ],
        ),
      ),
      ColoredBox(
        color: context.colors.page,
        child: SizedBox(width: Splitter.thicknessOf(context.shape)),
      ),
      Expanded(
        child: current == SettingsPage.outputs
            ? page
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskBar(title: current.label),
                  Expanded(child: page),
                ],
              ),
      ),
    ],
  );
}

/// L'elenco delle pagine, dove i riquadri sono a filo.
class _Nav extends ConsumerWidget {
  const _Nav(this.current);

  final SettingsPage current;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final page in SettingsPage.of(context.shape.look.mode))
        NavItem(
          label: page.label,
          selected: page == current,
          onTap: () => ref.read(settingsPageProvider.notifier).open(page),
        ),
    ],
  );
}

class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(settingsProvider.select((s) => s.appearance));
    final shape = context.shape;
    void change(Appearance next) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(appearance: next));
    return PageBody(
      title: 'Aspetto',
      children: [
        SettingGroup(
          'Colore dell’app',
          children: [
            CardGrid(
              minWidth: 170,
              children: [
                for (final ground in Ground.values)
                  _LookCard(
                    title: ground.label,
                    appearance: appearance.copyWith(ground: ground),
                    selected: ground == appearance.ground,
                    onTap: () => change(appearance.copyWith(ground: ground)),
                  ),
              ],
            ),
          ],
        ),
        if (shape.look.mode == AppMode.full)
          SettingGroup(
            'Stile',
            children: [
              CardGrid(
                minWidth: 170,
                children: [
                  for (final look in const [AppLook.metro, AppLook.desk])
                    _LookCard(
                      title: look.label,
                      detail: look == AppLook.metro
                          ? 'Nomi grandi e riquadri tondi'
                          : 'Schede in alto e riquadri a filo',
                      appearance: appearance.copyWith(look: look),
                      selected: look == appearance.look,
                      // Cambiando stile l'editor dei temi si ridisegna.
                      onTap: () => ref
                          .read(themeEditorProvider.notifier)
                          .leave(
                            () => ref
                                .read(settingsProvider.notifier)
                                .change(
                                  (s) => s.copyWith(
                                    fullLook: look,
                                    appearance: s.appearance.copyWith(
                                      look: look,
                                    ),
                                  ),
                                ),
                          ),
                    ),
                ],
              ),
            ],
          ),
        Setting(
          'Colore in evidenza',
          detail: shape.isDense
              ? 'Quello di ciò che è in proiezione'
              : 'Quello di ciò che scegli e di ciò che è in proiezione',
          Swatches([
            for (final accent in Accent.values)
              SwatchButton(
                color: accent.of(appearance.ground.brightness),
                semanticLabel: accent.label,
                selected: accent == appearance.accent,
                onTap: () => change(appearance.copyWith(accent: accent)),
              ),
          ]),
        ),
        // I riquadri a filo non si muovono.
        if (!shape.isFlat)
          Setting(
            'Animazioni',
            SegmentedSelector(
              options: {for (final s in MotionSpeed.values) s: s.label},
              value: appearance.speed,
              onChanged: (v) => change(appearance.copyWith(speed: v)),
            ),
          ),
        const _Mode(),
      ],
    );
  }
}

/// In che modalità si è, e il pulsante per l'altra.
class _Mode extends ConsumerWidget {
  const _Mode();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final full = context.shape.look.mode == AppMode.full;
    final other = full ? AppMode.simple : AppMode.full;
    return Setting(
      'Modalità ${full ? 'Completa' : 'Semplice'}',
      detail: full
          ? 'Semplice ha solo l’essenziale. Quello che prepari qui continua a '
                'funzionare'
          : 'Completa ha anche l’editor dei temi, più schermi e la diretta',
      AppButton(
        label: 'Passa a ${other.label}',
        onTap: () => ref.read(modeQuestionProvider.notifier).ask(other),
      ),
    );
  }
}

/// L'app in piccolo con un altro colore o un altro stile.
class _LookCard extends StatelessWidget {
  const _LookCard({
    required this.title,
    this.detail,
    required this.appearance,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String? detail;
  final Appearance appearance;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OptionCard(
    compact: true,
    title: title,
    subtitle: detail,
    selected: selected,
    preview: ClipRRect(
      borderRadius: BorderRadius.circular(context.shape.picture),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: CustomPaint(painter: _LookPainter(appearance)),
      ),
    ),
    onTap: onTap,
  );
}

/// Su una tela 160×90, con i colori veri di quell'aspetto.
class _LookPainter extends CustomPainter {
  const _LookPainter(this.appearance);

  final Appearance appearance;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 160, size.height / 90);
    final c = PresenterColors.of(
      appearance.ground,
      appearance.accent,
      appearance.look,
    );
    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          Paint()..color = color,
        );
    box(0, 0, 160, 90, 0, c.page);
    final flat = appearance.look == AppLook.desk;
    final (top, gap, edge, r) = flat
        ? (9.0, 1.5, 0.0, 0.0)
        : (20.0, 4.0, 8.0, 5.0);
    for (var i = 0; i < 3; i++) {
      if (flat) {
        box(i * 22, 0, 21, 8, 0, i == 0 ? c.panel : c.page);
        box(i * 22 + 5, 3, 11, 2, 0.5, i == 0 ? c.ink : c.muted);
      } else {
        box(edge + i * 28, 8, 22, 5, 1.5, i == 0 ? c.ink : c.faint);
      }
    }
    final width = 160 - edge * 2;
    final height = 90 - top - (flat ? 5 : 8);
    final columns = appearance.look == AppLook.simple
        ? const [0.68, 0.32]
        : const [0.2, 0.48, 0.32];
    var x = edge;
    for (final (i, share) in columns.indexed) {
      final w = (width - gap * (columns.length - 1)) * share;
      final live = i == columns.length - 2;
      if (appearance.look == AppLook.simple && i == 0) {
        for (var n = 0; n < 4; n++) {
          final half = (w - gap) / 2;
          box(
            x + n % 2 * (half + gap),
            top + n ~/ 2 * 18,
            half,
            14,
            r,
            n == 2 ? c.live : c.panel,
          );
        }
      } else {
        box(x, top, w, height, r, c.panel);
        for (var n = 0; n < 4; n++) {
          final on = live && n == 1;
          box(x + 4, top + 5 + n * 12, w - 8, 9, r / 2, on ? c.live : c.card);
        }
      }
      x += w + gap;
    }
  }

  @override
  bool shouldRepaint(_LookPainter old) => old.appearance != appearance;
}
