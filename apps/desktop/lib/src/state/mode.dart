import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'navigation.dart';
import 'settings.dart';
import 'theme_editor.dart';
import 'toast.dart';

/// Il passaggio da una modalità all'altra, mentre lo si sta chiedendo.
@immutable
class ModeQuestion {
  const ModeQuestion(this.to, [this.then]);

  final AppMode to;

  /// Cosa fare appena arrivati, per esempio aprire gli output.
  final VoidCallback? then;
}

final modeQuestionProvider = NotifierProvider<ModeQuestions, ModeQuestion?>(
  ModeQuestions.new,
);

/// Passa da Semplice a Completa e al contrario. Cambia ciò che si può
/// modificare, mai ciò che è a schermo.
class ModeQuestions extends Notifier<ModeQuestion?> {
  @override
  ModeQuestion? build() => null;

  AppMode get _now => ref.read(settingsProvider).appearance.look.mode;

  void ask(AppMode to, {VoidCallback? then}) {
    if (to == _now) {
      then?.call();
    } else {
      state = ModeQuestion(to, then);
    }
  }

  void stay() => state = null;

  /// Prima si chiede cosa fare delle modifiche a un tema.
  void go() {
    final question = state;
    if (question == null) return;
    state = null;
    ref.read(themeEditorProvider.notifier).leave(() => _go(question));
  }

  void _go(ModeQuestion question) {
    final sections = ref.read(sectionProvider.notifier);
    final pages = ref.read(settingsPageProvider.notifier);
    final section = ref.read(sectionProvider);
    ref.read(themeEditorProvider.notifier).close();
    ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            appearance: s.appearance.copyWith(look: s.lookOf(question.to)),
          ),
        );
    // Si resta dove si era: i temi in Semplice sono una pagina delle
    // impostazioni, in Completa hanno la loro sezione.
    if (section == Section.themes) {
      pages.open(SettingsPage.themes);
      sections.goTo(Section.settings);
    } else if (section == Section.settings &&
        ref.read(settingsPageProvider) == SettingsPage.themes) {
      sections.goTo(Section.themes);
    }
    final back = question.to == AppMode.full ? AppMode.simple : AppMode.full;
    ref
        .read(toastProvider.notifier)
        .display(
          ToastMessage(
            'Ora sei in ${question.to.label}',
            'Sugli schermi non è cambiato nulla.',
            action: 'Torna a ${back.label}',
            onAction: () {
              ref.read(toastProvider.notifier).close();
              _go(ModeQuestion(back));
            },
          ),
        );
    question.then?.call();
  }
}
