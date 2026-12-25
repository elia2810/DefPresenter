import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../platform/finder.dart';
import '../platform/phone.dart';
import '../state/link.dart';
import '../state/store.dart';
import '../widgets/center_panel.dart';
import 'qr_box.dart';

/// Cosa mostra la schermata per collegarsi.
enum LinkWay {
  start,

  /// La fotocamera è accesa.
  camera,

  /// L'indirizzo scritto a mano.
  address,
}

final linkWayProvider = NotifierProvider<LinkWayController, LinkWay>(
  LinkWayController.new,
);

class LinkWayController extends Notifier<LinkWay> {
  @override
  LinkWay build() {
    // Quando ci si collega la volta dopo si ricomincia da capo.
    ref.listen(linkProvider, (_, link) {
      if (link.connected) state = LinkWay.start;
    });
    return LinkWay.start;
  }

  void show(LinkWay way) => state = way;
}

/// Vero se si può cercare in rete senza che Android apra una sua finestra.
final canSearchProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(phoneProvider).hasLocalNetwork(),
);

/// I PC trovati in rete, finché si guarda questa schermata.
final foundPcsProvider = StreamProvider.autoDispose<List<FoundPc>>((
  ref,
) async* {
  yield const [];
  if (!await ref.watch(canSearchProvider.future)) return;
  yield* ref.watch(finderProvider).find();
});

/// Il primo passo: scegliere il PC.
class LinkPage extends ConsumerWidget {
  const LinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem = ref.watch(linkProvider.select((l) => l.problem));
    return CenterPanel(
      title: 'Collegati al PC',
      text:
          'Telefono e PC devono stare sulla stessa rete Wi-Fi. Internet non '
          'serve.',
      children: [
        if (problem != null) _Problem(problem),
        if (ref.watch(linkWayProvider) == LinkWay.address)
          const RiseIn(key: ValueKey('indirizzo'), child: _AddressForm())
        else ...[
          const RiseIn(delay: Duration(milliseconds: 150), child: _Qr()),
          const RiseIn(delay: Duration(milliseconds: 250), child: _Found()),
          RiseIn(
            delay: const Duration(milliseconds: 350),
            child: WideButton(
              label: 'Scrivi l’indirizzo a mano',
              onTap: () =>
                  ref.read(linkWayProvider.notifier).show(LinkWay.address),
            ),
          ),
        ],
      ],
    );
  }
}

/// Chiede il permesso di rete, se manca, e poi si collega.
Future<void> connectTo(
  BuildContext context,
  WidgetRef ref,
  KnownPc pc, {
  String code = '',
}) async {
  final link = ref.read(linkProvider.notifier);
  if (!await ref.read(phoneProvider).hasLocalNetwork()) {
    if (!context.mounted) return;
    if (!await askLocalNetwork(context, ref)) return;
  }
  await link.connect(pc, code: code);
}

/// Prima della domanda di Android, che parla di «dispositivi vicini», si
/// spiega a cosa serve. Vero se il permesso c'è.
Future<bool> askLocalNetwork(BuildContext context, WidgetRef ref) async {
  final phone = ref.read(phoneProvider);
  final goOn = await showGeneralDialog<bool>(
    context: context,
    barrierColor: const Color(0x00000000),
    pageBuilder: (context, _, _) => ModalLayer(
      label: 'Permesso per il Wi-Fi',
      maxWidth: 420,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            const Heading(
              'Serve un permesso',
              'Android ti chiederà di trovare i dispositivi vicini. DefPresenter '
                  'lo usa solo per parlare con il PC sulla stessa rete Wi-Fi.',
            ),
            WideButton(
              label: 'Continua',
              primary: true,
              onTap: () => Navigator.pop(context, true),
            ),
            WideButton(
              label: 'Non ora',
              onTap: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    ),
  );
  if (goOn != true) return false;
  final given = await phone.askLocalNetwork();
  ref.invalidate(canSearchProvider);
  if (!given) ref.read(linkProvider.notifier).permissionDenied();
  return given;
}

class _Problem extends ConsumerWidget {
  const _Problem(this.problem);

  final LinkProblem problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pc = ref.watch(linkProvider.select((l) => l.pc));
    final (title, detail) = switch (problem) {
      LinkProblem.unreachable => (
        '${pc?.label ?? 'Il PC'} non risponde',
        'Controlla che il telefono sia sulla stessa rete e che sul PC, in '
            'Impostazioni, Telefono e tablet, il collegamento sia acceso e '
            'senza avvisi. Alcune reti Wi-Fi non lasciano parlare i '
            'dispositivi tra loro.',
      ),
      LinkProblem.permission => (
        'Manca il permesso per il Wi-Fi',
        'Senza, il telefono non può parlare con il PC. Si dà nelle '
            'impostazioni di Android, alla voce Dispositivi vicini.',
      ),
      LinkProblem.removed => (
        'Il PC ti ha scollegato',
        'Puoi collegarti di nuovo. Per comandare servirà il codice.',
      ),
      LinkProblem.version => (
        'Versioni diverse',
        'Aggiorna DefPresenter sul telefono e sul PC, poi riprova.',
      ),
      LinkProblem.full => (
        'Troppi dispositivi collegati',
        'Il PC non ne accetta altri. Riprova tra poco.',
      ),
    };
    return Notice(
      title: title,
      detail: detail,
      actions: [
        if (problem == LinkProblem.permission)
          AppButton(
            label: 'Apri le impostazioni',
            primary: true,
            onTap: ref.read(phoneProvider).openAppSettings,
          )
        else if (pc != null && problem != LinkProblem.version)
          AppButton(
            label: 'Riprova',
            primary: true,
            onTap: () => connectTo(context, ref, pc),
          ),
        AppButton(
          label: 'Chiudi',
          onTap: ref.read(linkProvider.notifier).clearProblem,
        ),
      ],
    );
  }
}

class _Qr extends ConsumerWidget {
  const _Qr();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final way = ref.read(linkWayProvider.notifier);
    return QrBox(
      scanning: ref.watch(linkWayProvider) == LinkWay.camera,
      onStart: () => way.show(LinkWay.camera),
      onLink: (link) {
        way.show(LinkWay.start);
        unawaited(HapticFeedback.mediumImpact());
        unawaited(
          connectTo(
            context,
            ref,
            KnownPc(host: link.host, port: link.port, serverId: link.serverId),
          ),
        );
      },
    );
  }
}

class _Found extends ConsumerWidget {
  const _Found();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final canSearch = ref.watch(canSearchProvider).value;
    final found = ref.watch(foundPcsProvider).value ?? const [];
    final link = ref.watch(linkProvider);
    if (canSearch == null) return const SizedBox(height: 92);
    if (!canSearch) {
      return WideButton(
        label: 'Cerca i PC in rete',
        onTap: () => askLocalNetwork(context, ref),
      );
    }
    // Scelto con il QR o a mano: non è detto che sia tra quelli trovati.
    final other =
        link.phase == LinkPhase.connecting &&
            !found.any((p) => p.host == link.pc?.host)
        ? link.pc
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Oppure scegli un PC trovato in rete',
            style: TextStyles.small.copyWith(color: colors.muted),
          ),
        ),
        if (other != null)
          _PcRow(name: other.label, host: other.host, busy: true),
        for (final pc in found)
          _PcRow(
            name: pc.name,
            host: pc.host,
            busy:
                link.phase == LinkPhase.connecting && link.pc?.host == pc.host,
            onTap: () => connectTo(
              context,
              ref,
              KnownPc(
                host: pc.host,
                port: pc.port,
                name: pc.name,
                serverId: pc.serverId,
              ),
            ),
          ),
        if (found.isEmpty && other == null)
          const InfoRow(
            title: 'Cerco i PC…',
            detail: 'Sul PC il collegamento deve essere acceso.',
          ),
      ],
    );
  }
}

class _PcRow extends StatelessWidget {
  const _PcRow({
    required this.name,
    required this.host,
    required this.busy,
    this.onTap,
  });

  final String name;
  final String host;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: busy ? null : onTap,
      radius: Metrics.rowRadius,
      builder: (context, state) => Surface(
        color: state.pressed ? colors.cardHover : colors.card,
        radius: Metrics.rowRadius,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: TextStyles.rowTitle),
                  if (host != name)
                    Text(
                      host,
                      style: TextStyles.small.copyWith(color: colors.muted),
                    ),
                ],
              ),
            ),
            Text(
              busy ? 'Collego…' : 'Collega',
              style: TextStyles.label.copyWith(color: colors.accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm();

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final _address = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(
      linkProvider.select((l) => l.phase == LinkPhase.connecting),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        AppField(
          label: 'Indirizzo IP del PC',
          hint: '192.168.1.20',
          controller: _address,
          large: true,
          // Cifre, punto e due punti: basta per un indirizzo con la porta.
          keyboardType: TextInputType.datetime,
        ),
        AppField(
          label: 'Codice, solo se devi comandare',
          hint: 'Facoltativo',
          controller: _code,
          large: true,
          keyboardType: TextInputType.number,
        ),
        ListenableBuilder(
          listenable: _address,
          builder: (context, _) {
            final pc = parseAddress(_address.text);
            return WideButton(
              label: busy ? 'Collego…' : 'Collega',
              primary: true,
              onTap: busy || pc == null
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      unawaited(
                        connectTo(context, ref, pc, code: _code.text.trim()),
                      );
                    },
            );
          },
        ),
        WideButton(
          label: 'Torna al QR',
          onTap: () => ref.read(linkWayProvider.notifier).show(LinkWay.start),
        ),
      ],
    );
  }
}

/// "192.168.1.20", con la porta solo se non è quella solita: "…:47471".
KnownPc? parseAddress(String text) {
  final parts = text.trim().replaceAll(',', '.').split(':');
  if (parts.length > 2) return null;
  final host = parts.first.trim();
  final port = parts.length == 2
      ? int.tryParse(parts[1].trim()) ?? 0
      : PairingLink.defaultPort;
  final numbers = host.split('.').map(int.tryParse).toList();
  final valid =
      numbers.length == 4 &&
      numbers.every((n) => n != null && n >= 0 && n <= 255) &&
      port > 0 &&
      port <= 65535;
  return valid ? KnownPc(host: host, port: port) : null;
}
