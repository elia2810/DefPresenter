import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/link.dart';
import '../state/navigation.dart';
import '../widgets/center_panel.dart';

/// Il codice a sei cifre, quando si vuole comandare e non si può ancora.
class CodeDialog extends ConsumerWidget {
  const CodeDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(codeRequestProvider);
    // Il permesso può arrivare anche dal PC mentre si scrive.
    ref.listen(linkProvider.select((l) => l.canCommand), (_, can) {
      if (can && ref.read(codeRequestProvider) != CodeRequest.closed) {
        ref.read(codeRequestProvider.notifier).close();
        ref.read(modeProvider.notifier).drive();
      }
    });
    if (request == CodeRequest.closed) return const SizedBox();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ModalLayer(
          label: 'Codice per comandare',
          maxWidth: 420,
          child: _Form(taken: request == CodeRequest.taken),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.taken});

  /// Il PC ha appena tolto il permesso.
  final bool taken;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _code = TextEditingController();
  String? _problem;
  bool _checking = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String get _digits => _code.text.replaceAll(' ', '');

  Future<void> _unlock() async {
    if (_digits.length < 6 || _checking) return;
    setState(() => _checking = true);
    final failed = await ref.read(linkProvider.notifier).claim(_digits);
    // Se è giusto la finestra si chiude da sola, appena arriva il permesso.
    if (!mounted) return;
    setState(() {
      _checking = false;
      _problem = failed == null ? null : _explain(failed);
    });
  }

  static String _explain(RequestFailed failed) => switch (failed.reason) {
    ErrorCode.wrongCode => switch (failed.attemptsLeft) {
      null => 'Codice sbagliato.',
      0 => 'Codice sbagliato. Aspetta un minuto prima di riprovare.',
      1 =>
        'Codice sbagliato. Puoi riprovare ancora una volta in questo minuto.',
      final left =>
        'Codice sbagliato. Puoi riprovare ancora $left volte in questo minuto.',
    },
    ErrorCode.tooManyAttempts =>
      'Troppi tentativi. Aspetta un minuto e riprova.',
    ErrorCode.disconnected => 'Il PC non risponde. Riprova tra poco.',
    _ => 'Non ha funzionato. Riprova.',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = TextStyles.strong.copyWith(
      fontSize: 36,
      height: 1.2,
      color: colors.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Metrics.blockRadius),
      borderSide: BorderSide(color: color, width: 2),
    );
    final edge = _problem == null
        ? colors.card.withValues(alpha: 0)
        : colors.accent;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Heading(
              'Serve il codice',
              widget.taken
                  ? 'Dal PC ti hanno tolto il permesso di comandare. Il codice '
                        'è in Impostazioni, Telefono e tablet.'
                  : 'Lo trovi sul PC, in Impostazioni, Telefono e tablet. Si '
                        'scrive una volta sola.',
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              ExcludeSemantics(
                child: Text('Codice a 6 cifre', style: TextStyles.medium),
              ),
              MergeSemantics(
                child: Semantics(
                  label: 'Codice a 6 cifre',
                  child: TextField(
                    controller: _code,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    textAlign: TextAlign.center,
                    style: style,
                    inputFormatters: const [_CodeFormatter()],
                    onChanged: (_) => setState(() => _problem = null),
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: colors.card,
                      hintText: '000 000',
                      hintStyle: style.copyWith(color: colors.muted),
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      border: border(edge),
                      enabledBorder: border(edge),
                      focusedBorder: border(edge),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_problem case final problem?)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  problem,
                  style: TextStyles.medium.copyWith(color: colors.accent),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              WideButton(
                label: 'Sblocca il comando',
                primary: true,
                onTap: _digits.length < 6 || _checking ? null : _unlock,
              ),
              WideButton(
                label: 'Resta in Canto',
                onTap: () {
                  ref.read(codeRequestProvider.notifier).close();
                  ref.read(modeProvider.notifier).sing();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "482913" si legge meglio come "482 913".
class _CodeFormatter extends TextInputFormatter {
  const _CodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 6) digits = digits.substring(0, 6);
    final text = digits.length > 3
        ? '${digits.substring(0, 3)} ${digits.substring(3)}'
        : digits;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
