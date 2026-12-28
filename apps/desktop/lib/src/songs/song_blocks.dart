import 'package:flutter/foundation.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';

/// Una parte di un canto mentre lo si scrive.
///
/// Un canto resta un testo unico: le parti si ricavano dalle slide del motore e
/// tornano testo con [textOf]. Qui non si decide mai dove finisce una slide.
@immutable
class SongBlock {
  const SongBlock({required this.text, this.kind, this.name = ''});

  /// Da una slide del motore. [index] è la sua posizione: senza un nome suo si
  /// chiama "Slide 3", e quel nome non va scritto nel testo.
  factory SongBlock.of(SlideData slide, int index) {
    final label = slide.label.trim();
    if (label == 'Slide ${index + 1}') return SongBlock(text: slide.text);
    final numbered = RegExp(r'^(\S+)(?: \d+)?$').firstMatch(label);
    final kind = numbered == null ? null : VerseKind.of(numbered[1]!);
    if (kind == null) return SongBlock(text: slide.text, name: label);
    return SongBlock(
      text: slide.text,
      kind: kind,
      // "Ponte" resta "Ponte".
      name: numbered![1]! == kind.label ? '' : numbered[1]!,
    );
  }

  final String text;

  /// `null` se ha un nome libero, oppure nessun nome.
  final VerseKind? kind;

  /// Il nome libero, o come si chiama qui [kind] se non con il nome solito.
  final String name;

  bool get isEmpty => text.trim().isEmpty;

  SongBlock withText(String text) =>
      SongBlock(text: text, kind: kind, name: name);

  /// Una parentesi quadra dentro al nome lo farebbe diventare testo da
  /// proiettare: si toglie.
  SongBlock named(VerseKind? kind, [String name = '']) => SongBlock(
    text: text,
    kind: kind,
    name: name.replaceAll(RegExp(r'[\[\]\n]'), '').trim(),
  );

  @override
  bool operator ==(Object other) =>
      other is SongBlock &&
      other.text == text &&
      other.kind == kind &&
      other.name == name;

  @override
  int get hashCode => Object.hash(text, kind, name);
}

/// Il nome di ogni parte. I numeri si mettono da soli: le strofe li hanno
/// sempre, le altre solo se ce n'è più di una diversa. Due parti uguali sono la
/// stessa, ripetuta.
List<String> labelsOf(List<SongBlock> blocks) {
  String base(SongBlock b) => b.name.isEmpty ? b.kind!.label : b.name;
  final texts = <String, List<String>>{};
  for (final block in blocks) {
    if (block.kind == null) continue;
    final known = texts.putIfAbsent(base(block), () => []);
    final text = block.text.trim();
    // Quelle ancora da scrivere non sono uguali tra loro.
    if (text.isEmpty || !known.contains(text)) known.add(text);
  }
  final written = <String, int>{};
  var slides = 0;
  return [
    for (final block in blocks)
      () {
        if (!block.isEmpty) slides++;
        if (block.kind == null) {
          return block.name.isEmpty
              ? 'Slide ${block.isEmpty ? slides + 1 : slides}'
              : block.name;
        }
        final name = base(block);
        final known = texts[name]!;
        if (block.kind != VerseKind.verse && known.length < 2) return name;
        final text = block.text.trim();
        if (text.isNotEmpty) return '$name ${known.indexOf(text) + 1}';
        final from = written[name] ?? 0;
        final at = known.indexOf('', from);
        written[name] = at + 1;
        return '$name ${at + 1}';
      }(),
  ];
}

/// Il testo del canto, da salvare e da dividere in slide. Le parti vuote non ci
/// sono: il loro nome passerebbe a quella dopo.
String textOf(List<SongBlock> blocks) {
  final labels = labelsOf(blocks);
  return [
    for (final (i, block) in blocks.indexed)
      if (!block.isEmpty)
        [
          if (block.kind != null || block.name.isNotEmpty) '[${labels[i]}]',
          block.text.trim(),
        ].join('\n'),
  ].join('\n\n');
}

/// Solo le parole, senza nomi, per scrivere o incollare tutto insieme.
String wordsOf(List<SongBlock> blocks) => [
  for (final block in blocks)
    if (!block.isEmpty) block.text.trim(),
].join('\n\n');

/// Le parti di un testo scritto o incollato tutto insieme.
///
/// Quelle che c'erano già ([before]) tengono il loro nome, e così quelle che ce
/// l'hanno nel testo. Tra le altre, ciò che si ripete uguale è il ritornello.
List<SongBlock> blocksFrom(List<SlideData> slides, List<SongBlock> before) {
  final left = [
    for (final block in before)
      if (!block.isEmpty) block,
  ];
  final samePlaces = left.length == slides.length;
  final count = <String, int>{};
  for (final slide in slides) {
    count.update(slide.text.trim(), (n) => n + 1, ifAbsent: () => 1);
  }
  final places = [...left];
  return [
    for (final (i, slide) in slides.indexed)
      () {
        final written = SongBlock.of(slide, i);
        if (written.kind != null || written.name.isNotEmpty) return written;
        final same = left.indexWhere((b) => b.text.trim() == slide.text.trim());
        if (same >= 0) return left.removeAt(same).withText(slide.text);
        // Una parola corretta non fa perdere il nome.
        if (samePlaces) return places[i].withText(slide.text);
        return written.named(
          count[slide.text.trim()]! > 1 ? VerseKind.chorus : VerseKind.verse,
        );
      }(),
  ];
}
