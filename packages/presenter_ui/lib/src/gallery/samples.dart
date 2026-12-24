part of '../../gallery.dart';

// Testi segnaposto, gli stessi del mockup. Mai canti o versetti veri.
const _lines = [
  'Qui va la prima riga della strofa,',
  'poi una seconda riga un poco più lunga,',
  'una terza riga breve,',
  'e la quarta chiude il pensiero.',
  'Una quinta riga, se serve,',
  "e infine l'ultima riga.",
];

String _sample(int count, [int from = 0]) =>
    [for (var i = 0; i < count; i++) _lines[(from + i) % _lines.length]]
        .join('\n');

class _Song {
  const _Song(this.title, this.author, this.blocks);

  final String title;
  final String author;

  /// Etichetta, numero di righe, riga da cui partire.
  final List<(String, int, int)> blocks;
}

const _songs = [
  _Song('Canto di esempio', 'Autore di esempio', [
    ('Strofa 1', 6, 0),
    ('Strofa 2', 6, 1),
    ('Strofa 3', 6, 2),
  ]),
  _Song('Canto di apertura', 'Tradizionale', [
    ('Strofa 1', 3, 0),
    ('Ritornello', 3, 2),
    ('Strofa 2', 3, 3),
    ('Strofa 3', 3, 1),
  ]),
  _Song('Canto della sera', 'Autore di esempio', [
    ('Strofa 1', 4, 0),
    ('Strofa 2', 4, 1),
    ('Strofa 3', 4, 2),
  ]),
  _Song('Canto di Natale', 'Tradizionale', [
    ('Strofa 1', 4, 0),
    ('Strofa 2', 4, 2),
  ]),
  _Song('Canto di lode', 'Secondo autore', [
    ('Strofa 1', 4, 0),
    ('Ritornello', 2, 3),
    ('Strofa 2', 4, 1),
  ]),
  _Song('Canto con etichette libere', 'Terzo autore', [
    ('Lode', 3, 0),
    ('Sole', 3, 1),
    ('Luna', 4, 2),
    ('Acqua', 3, 3),
  ]),
  _Song('Inno di esempio', 'Secondo autore', [
    ('Strofa 1', 4, 0),
    ('Strofa 2', 4, 1),
  ]),
  _Song('Canto del mattino', 'Quarto autore', [
    ('Strofa 1', 4, 0),
    ('Strofa 2', 4, 2),
  ]),
  _Song(
    'Canto con un titolo lungo per provare lo spazio',
    'Autore di esempio, trad. Secondo autore',
    [('Strofa 1', 5, 0), ('Strofa 2', 5, 1)],
  ),
  _Song('Canto di chiusura', 'Terzo autore', [
    ('Strofa 1', 4, 0),
    ('Strofa 2', 4, 1),
  ]),
];

/// Colonne della tavola: gruppo e sigle, allineate in basso.
const _table = [
  (BookGroup.pentateuch, 'Gen Es Lev Num Dt'),
  (BookGroup.history, 'Gs Gdc Rt 1Sam 2Sam 1Re'),
  (BookGroup.history, '2Re 1Cr 2Cr Esd Ne Est'),
  (BookGroup.poetry, 'Gb Sal Pr Ec Ct'),
  (BookGroup.majorProphets, 'Is Ger Lam Ez Dan'),
  (BookGroup.minorProphets, 'Os Gl Am Abd Gio Mi'),
  (BookGroup.minorProphets, 'Na Ab Sof Ag Zc Mal'),
  (BookGroup.gospelsAndActs, 'Mt Mc Lc Gv At'),
  (BookGroup.paul, 'Rm 1Cor 2Cor Gal Ef'),
  (BookGroup.paul, 'Fil Col 1Ts 2Ts'),
  (BookGroup.paul, '1Tm 2Tm Tt Fm'),
  (BookGroup.otherLetters, 'Eb Gc 1Pt 2Pt 1Gv'),
  (BookGroup.otherLetters, '2Gv 3Gv Gd Ap'),
];
