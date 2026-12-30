import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/look.dart';
import '../state/projection.dart';
import '../state/remote.dart';
import '../state/settings.dart';
import '../state/toast.dart';
import 'page_body.dart';

/// Chi può seguire e comandare dal telefono.
class RemotePage extends ConsumerWidget {
  const RemotePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider.select((s) => s.remoteOn));
    final remote = ref.watch(remoteProvider).value;
    return PageBody(
      title: 'Telefoni',
      children: [
        SwitchSetting(
          title: 'Consenti il collegamento a questo PC',
          detail:
              'Se lo spegni nessun telefono si collega, nemmeno per leggere',
          value: on,
          onChanged: (on) => ref
              .read(settingsProvider.notifier)
              .change((s) => s.copyWith(remoteOn: on)),
        ),
        if (on && remote != null && remote.enabled) ...[
          if (remote.problem case final problem?)
            Bare(InfoRow(title: 'Il collegamento non parte', detail: problem))
          else if (remote.networks.isEmpty)
            const Bare(
              InfoRow(
                title: 'Questo PC non è in rete',
                detail:
                    'Collegalo allo stesso Wi-Fi dei telefoni, o con un cavo.',
              ),
            )
          else ...[
            if (remote.blocked case final reason?)
              Bare(_Blocked(remote, reason)),
            Bare(
              LayoutBuilder(
                builder: (context, constraints) => constraints.maxWidth < 780
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          _Pairing(remote),
                          const _Mirror(beside: false),
                        ],
                      )
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            Expanded(flex: 8, child: _Pairing(remote)),
                            const Expanded(
                              flex: 5,
                              child: _Mirror(beside: true),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ],
          _Devices(remote.devices),
        ],
      ],
    );
  }
}

class _Blocked extends ConsumerWidget {
  const _Blocked(this.remote, this.reason);

  final RemoteState remote;
  final BlockedReason reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final public = reason == BlockedReason.publicNetwork;
    final wifi = _network(remote)?.name == 'Wi-Fi';
    return Notice(
      title: 'I telefoni non riescono a collegarsi',
      detail: public
          ? 'Windows considera pubblica questa rete e blocca DefPresenter. Se '
                'è la rete della chiesa, impostala come privata.'
          : 'Il firewall di Windows blocca DefPresenter. Se vedi la sua '
                'domanda premi Consenti, altrimenti aggiungi DefPresenter alle '
                'app consentite.',
      actions: [
        AppButton(
          label: public
              ? 'Apri le impostazioni di rete'
              : 'Apri le app consentite',
          primary: true,
          onTap: () => ref.read(openSystemPageProvider)(
            !public
                ? SystemPage.firewall
                : wifi
                ? SystemPage.wifi
                : SystemPage.ethernet,
          ),
        ),
        AppButton(
          label: 'Riprova',
          onTap: ref.read(engineProvider).checkRemoteAgain,
        ),
      ],
    );
  }
}

NetworkItem? _network(RemoteState remote) =>
    remote.networks.where((n) => n.id == remote.networkId).firstOrNull;

class _Pairing extends ConsumerWidget {
  const _Pairing(this.remote);

  final RemoteState remote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final muted = TextStyles.small.copyWith(color: colors.muted);
    final network = _network(remote);
    final code = remote.code;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(context.shape.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 20,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (remote.qr.isNotEmpty)
              QrView(
                dark: remote.qr,
                semanticLabel: 'QR per collegare un telefono',
              ),
            SizedBox(
              width: 270,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inquadra il QR per Canto e Specchio',
                    style: TextStyles.medium,
                  ),
                  if (network != null)
                    // Il testo si allinea al resto, non il bordo del pulsante.
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: MenuButton<String>(
                        small: true,
                        width: 270,
                        label: '${network.name}, ${network.address}',
                        value: network.id,
                        onSelected: (id) => ref
                            .read(settingsProvider.notifier)
                            .change((s) => s.copyWith(remoteNetwork: id)),
                        options: [
                          for (final n in remote.networks)
                            MenuOption(
                              value: n.id,
                              label: n.name,
                              detail: n.address,
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text('Codice per comandare', style: muted),
                  Semantics(
                    // Letto una cifra alla volta.
                    label: code.split('').join(' '),
                    excludeSemantics: true,
                    child: Text(
                      '${code.substring(0, 3)} ${code.substring(3)}',
                      style: TextStyles.strong.copyWith(
                        fontSize: 36,
                        height: 1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  NumberButton(
                    label: 'Nuovo codice',
                    raised: true,
                    onTap: ref.read(engineProvider).newRemoteCode,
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

/// Lo stesso schermo del proiettore, su un tablet o un telefono.
class _Mirror extends ConsumerWidget {
  const _Mirror({required this.beside});

  /// Accanto al QR c'è meno larghezza: l'anteprima sta sopra al testo.
  final bool beside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final live = ref.watch(liveProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(context.shape.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Flex(
          direction: beside ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: beside
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          spacing: beside ? 12 : 20,
          children: [
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(context.shape.picture),
                child: SizedBox(
                  width: 142,
                  height: 80,
                  child: SlideView(
                    live.content,
                    black: ref.watch(
                      projectionProvider.select((s) => s.value?.black ?? false),
                    ),
                    theme: ref.watch(liveThemeProvider),
                    idle: ref.watch(settingsProvider.select((s) => s.idle)),
                  ),
                ),
              ),
            ),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text('Specchio', style: TextStyles.medium),
                  Text(
                    'Un tablet o un telefono mostra a tutto schermo quello che '
                    'c’è sul proiettore. Si sceglie dal dispositivo e non serve '
                    'il codice.',
                    style: TextStyles.small.copyWith(color: colors.muted),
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

class _Devices extends ConsumerWidget {
  const _Devices(this.devices);

  final List<DeviceItem> devices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.read(engineProvider);
    final toast = ref.read(toastProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text('Dispositivi collegati', style: TextStyles.medium),
        if (devices.isEmpty)
          Text(
            'Nessun dispositivo collegato.',
            style: TextStyles.body.copyWith(color: context.colors.muted),
          ),
        for (final device in devices)
          InfoRow(
            key: ValueKey(device.id),
            leading: AppIcon(
              device.tablet ? IconPaths.tablet : IconPaths.phone,
              strokeWidth: 1.8,
            ),
            title: device.name,
            detail: device.connected
                ? null
                : 'Può comandare, ora non è collegato',
            trailing: [
              if (device.connected)
                NumberButton(
                  label: device.canCommand ? 'Può comandare' : 'Solo lettura',
                  semanticLabel:
                      '${device.name}: '
                      '${device.canCommand ? 'può comandare' : 'solo lettura'}'
                      ', cambia',
                  raised: true,
                  onTap: () => toast.guard(
                    'Il permesso non è cambiato',
                    () => engine.setDevicePermission(
                      device.id,
                      canCommand: !device.canCommand,
                    ),
                  ),
                ),
              NumberButton(
                icon: IconPaths.close,
                semanticLabel: device.connected
                    ? 'Scollega ${device.name}'
                    : 'Dimentica ${device.name}',
                onTap: () => toast.guard(
                  'Il dispositivo non si scollega',
                  () => engine.removeDevice(device.id),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
