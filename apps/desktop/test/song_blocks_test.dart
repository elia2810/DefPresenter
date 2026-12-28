import 'package:defpresenter_desktop/src/songs/song_blocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';

void main() {
  final engine = FakeEngine();
  List<SongBlock> read(String text) => [
    for (final (i, slide) in engine.splitText(text).indexed)
      SongBlock.of(slide, i),
  ];
  List<SongBlock> whole(String text, [List<SongBlock> before = const []]) =>
      blocksFrom(engine.splitText(text), before);
  SongBlock verse(String text) => SongBlock(text: text, kind: VerseKind.verse);
  SongBlock chorus(String text) =>
      SongBlock(text: text, kind: VerseKind.chorus);

  test('un canto aperto e salvato resta uguale', () {
    for (final text in const [
      '[Strofa 1]\nuno\n\n[Ritornello]\nrit\n\n[Strofa 2]\ndue\n\n[Ritornello]\nrit',
      '[Ritornello 1]\nuno\n\n[Ritornello 2]\ndue',
      'senza nome\n\n[Strofa 1]\nuno\n\nancora senza',
      '[Ponte]\nsu\n\n[Finale]\ngiù',
      '[Tutti insieme]\nuno\n\n[Strofa 2b]\ndue',
      '',
    ]) {
      expect(textOf(read(text)), text);
    }
  });

  test('i numeri si mettono da soli', () {
    expect(
      labelsOf([
        verse('uno'),
        chorus('rit'),
        verse('due'),
        chorus('rit'),
        verse('uno'),
        const SongBlock(text: 'libera'),
      ]),
      [
        'Strofa 1',
        'Ritornello',
        'Strofa 2',
        'Ritornello',
        'Strofa 1',
        'Slide 6',
      ],
    );
    expect(labelsOf([chorus('uno'), chorus('due')]), [
      'Ritornello 1',
      'Ritornello 2',
    ]);
    expect(labelsOf([verse('uno'), verse(''), verse('')]), [
      'Strofa 1',
      'Strofa 2',
      'Strofa 3',
    ]);
  });

  test('le parti vuote non finiscono nel testo', () {
    expect(textOf([chorus(' '), verse('uno')]), '[Strofa 1]\nuno');
    expect(textOf([verse('')]), '');
  });

  test('un nome a piacere non può finire sullo schermo', () {
    final block = verse('uno').named(null, ' [Tutti] insieme[ ');
    expect(block.name, 'Tutti insieme');
    expect(textOf([block]), '[Tutti insieme]\nuno');
  });

  test('un testo incollato: ciò che si ripete è il ritornello', () {
    expect(whole('uno\n\nrit\n\ndue\n\nrit').map((b) => b.kind), [
      VerseKind.verse,
      VerseKind.chorus,
      VerseKind.verse,
      VerseKind.chorus,
    ]);
    // I nomi già scritti contano di più.
    expect(
      textOf(whole('[Bridge]\nuno\n\ndue')),
      '[Bridge]\nuno\n\n[Strofa 1]\ndue',
    );
  });

  test('chi aveva un nome lo tiene, anche se si corregge una parola', () {
    final before = [
      verse('uno'),
      chorus('rit'),
      const SongBlock(text: 'altro'),
    ];
    expect(whole(wordsOf(before), before), before);
    expect(
      whole('uno\n\nritornello\n\naltro', before)[1],
      chorus('ritornello'),
    );
    // Se cambia il numero si ritrovano quelle rimaste uguali.
    expect(whole('nuova\n\nuno\n\nrit\n\naltro', before), [
      verse('nuova'),
      ...before,
    ]);
  });

  test('i nomi delle parti hanno un colore', () {
    expect(VerseKind.of('Strofa 2b'), VerseKind.verse);
    expect(VerseKind.of('Ponte'), VerseKind.bridge);
    expect(VerseKind.of('Slide 3'), isNull);
    expect(VerseKind.of('Versetto 1'), isNull);
    expect(VerseKind.of(''), isNull);
  });
}
