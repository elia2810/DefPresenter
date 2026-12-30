import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'output.dart';
import 'projection.dart';
import 'projector.dart';
import 'remote.dart';
import 'settings.dart';
import 'web_output.dart';

/// Un output e come va adesso.
class OutputNow {
  const OutputNow(
    this.output,
    this.place, {
    this.live = false,
    this.tablet = false,
    this.saved = true,
  });

  final Output output;

  /// Dove si vede, o perché non si vede.
  final String place;

  /// Le slide ci arrivano davvero.
  final bool live;
  final bool tablet;

  /// Falso per un telefono appena collegato, per cui non si è scelto nulla.
  final bool saved;

  bool get isMirror => output.kind == OutputKind.mirror;
}

/// Tutti i posti dove si vedono le slide. I telefoni e i tablet che fanno da
/// specchio compaiono da soli.
final outputsProvider = Provider<List<OutputNow>>((ref) {
  final settings = ref.watch(settingsProvider);
  final projector = ref.watch(projectorProvider).value;
  final web = ref.watch(webProvider).value;
  final ndi = ref.watch(ndiProvider).value;
  final devices = {
    for (final device in ref.watch(remoteProvider).value?.devices ?? const [])
      device.id: device as DeviceItem,
  };
  final outputs = [
    for (final output in settings.outputs)
      switch (output.kind) {
        OutputKind.screen => OutputNow(
          output,
          _screen(output, projector),
          live: projector.windowOf(output.id).status == ProjectorStatus.showing,
        ),
        OutputKind.web => () {
          final viewers = web?.viewers[output.key] ?? 0;
          return OutputNow(
            output,
            !output.on
                ? 'Pagina web, spenta'
                : web != null && web.port == null
                ? 'Pagina web, non parte'
                : viewers == 0
                ? 'Pagina web, nessuno la guarda'
                : 'Pagina web',
            live: output.on && viewers > 0,
          );
        }(),
        OutputKind.ndi => () {
          final viewers = ndi?.viewers[output.id];
          return OutputNow(
            output,
            !output.on
                ? 'NDI, spento'
                : ndi != null && !ndi.installed
                ? 'NDI da installare'
                : ndi != null && viewers == null
                ? 'NDI, non parte'
                : (viewers ?? 0) == 0
                ? 'NDI, nessuno lo guarda'
                : 'NDI',
            live: output.on && (viewers ?? 0) > 0,
          );
        }(),
        OutputKind.mirror => () {
          final device = devices[output.device];
          final here = device?.mirroring ?? false;
          return OutputNow(
            output,
            here ? _follows(settings, output) : 'Scollegato',
            live: here,
            tablet: device?.tablet ?? output.id.startsWith(_tablet),
          );
        }(),
      },
  ];
  final known = {for (final o in settings.moreOutputs) ?o.device};
  return [
    ...outputs,
    for (final device in devices.values)
      if (device.mirroring && !known.contains(device.id))
        () {
          final output = mirrorOf(settings, device);
          return OutputNow(
            output,
            _follows(settings, output),
            live: true,
            tablet: device.tablet,
            saved: false,
          );
        }(),
  ];
});

const _tablet = 'tablet-';

/// Un telefono per cui non si è ancora scelto nulla: fa vedere le stesse cose
/// dello schermo principale.
Output mirrorOf(AppSettings settings, DeviceItem device) {
  final main = settings.mainOutput;
  return Output(
    id: '${device.tablet ? _tablet : 'telefono-'}${device.id}',
    name: device.name,
    kind: OutputKind.mirror,
    device: device.id,
    follow: Output.main,
    songs: main.songs,
    bible: main.bible,
    rest: main.rest == OutputRest.black ? OutputRest.black : OutputRest.idle,
  );
}

String _follows(AppSettings settings, Output output) => output.follow == null
    ? 'Specchio, temi suoi'
    : 'Specchio, come ${settings.output(output.follow).name}';

String _screen(Output output, ProjectorState? projector) {
  if (!output.on) return 'Spento';
  if (output.screen == null) return 'Scegli lo schermo';
  return switch (projector.windowOf(output.id).status) {
    ProjectorStatus.opening => 'Si apre',
    ProjectorStatus.disconnected => 'Schermo scollegato',
    ProjectorStatus.onControlScreen => 'Lì c’è la regia',
    ProjectorStatus.failed => 'Non si apre',
    ProjectorStatus.off when projector == null => screenLabel(output, null),
    ProjectorStatus.off => 'Lo usa un altro output',
    ProjectorStatus.showing => screenLabel(output, projector),
  };
}

/// "Schermo 2, EPSON PJ".
String screenLabel(Output output, ProjectorState? projector) {
  final index = projector?.screens.indexWhere((s) => s.id == output.screen);
  return [
    if (index != null && index >= 0) 'Schermo ${index + 1}',
    if (output.screenName.isNotEmpty) output.screenName,
  ].join(', ');
}

/// L'output aperto nella sua pagina.
final openOutputProvider = NotifierProvider<OpenOutput, String>(OpenOutput.new);

class OpenOutput extends Notifier<String> {
  @override
  String build() => Output.main;

  void open(String id) => state = id;
}

/// Quello aperto, o il principale se intanto è sparito.
final shownOutputProvider = Provider<OutputNow>((ref) {
  final outputs = ref.watch(outputsProvider);
  final id = ref.watch(openOutputProvider);
  return outputs.where((o) => o.output.id == id).firstOrNull ?? outputs.first;
});

final outputActionsProvider = Provider(OutputActions.new);

/// Ciò che si può fare con gli output.
class OutputActions {
  OutputActions(this._ref);

  final Ref _ref;

  /// Ogni schermo in più è un'altra finestra da disegnare: tanti rallentano il
  /// PC.
  static const most = 8;

  void save(Output output) =>
      _ref.read(settingsProvider.notifier).change((s) => s.withOutput(output));

  void remove(Output output) => _ref
      .read(settingsProvider.notifier)
      .change((s) => s.withoutOutput(output.id));

  bool get canAdd =>
      _ref
          .read(settingsProvider)
          .moreOutputs
          .where((o) => o.kind != OutputKind.mirror)
          .length <
      most - 1;

  /// Un output nuovo, con i temi di quello principale. Uno schermo prende il
  /// primo libero, se c'è.
  void add(OutputKind kind) {
    final settings = _ref.read(settingsProvider);
    final main = settings.mainOutput;
    final used = {for (final o in settings.outputs) ?o.screen};
    final screen = kind == OutputKind.screen
        ? _ref
              .read(projectorProvider)
              .value
              ?.screens
              .where((s) => !s.control && !used.contains(s.id))
              .firstOrNull
        : null;
    final names = {for (final o in settings.outputs) o.name};
    final base = kind.isDrawn ? 'Diretta' : 'TV';
    var number = kind.isDrawn ? 1 : 2;
    String name() => number == 1 ? base : '$base $number';
    while (names.contains(name())) {
      number++;
    }
    final output = Output(
      id: 'output-${DateTime.now().microsecondsSinceEpoch}',
      name: name(),
      kind: kind,
      screen: screen?.id,
      screenName: screen?.name ?? '',
      key: kind == OutputKind.web ? Output.newKey() : '',
      songs: main.songs,
      bible: main.bible,
      rest: OutputRest.of(kind).first,
    );
    save(output);
    _ref.read(openOutputProvider.notifier).open(output.id);
  }

  /// Passa da uno schermo a una pagina web o a NDI, o al contrario.
  void changeKind(Output output, OutputKind kind) => save(
    output.copyWith(
      kind: kind,
      key: output.key.isEmpty ? Output.newKey() : null,
      rest: OutputRest.of(kind).contains(output.rest)
          ? null
          : OutputRest.of(kind).first,
    ),
  );
}

/// Ciò che c'è a schermo, per le anteprime di ogni output.
final blackProvider = Provider<bool>(
  (ref) => ref.watch(projectionProvider.select((s) => s.value?.black ?? false)),
);
