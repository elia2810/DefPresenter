//! Il canone: codice standard, gruppo, sigla e nome italiano di ogni libro.

/// Gruppi della tavola. L'ordine è quello delle colonne.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum BookGroup {
    Pentateuch,
    History,
    Poetry,
    MajorProphets,
    MinorProphets,
    GospelsAndActs,
    Paul,
    OtherLetters,
}

impl BookGroup {
    const ALL: [(Self, &'static str); 8] = [
        (Self::Pentateuch, "pentateuch"),
        (Self::History, "history"),
        (Self::Poetry, "poetry"),
        (Self::MajorProphets, "major_prophets"),
        (Self::MinorProphets, "minor_prophets"),
        (Self::GospelsAndActs, "gospels_and_acts"),
        (Self::Paul, "paul"),
        (Self::OtherLetters, "other_letters"),
    ];

    /// Il nome salvato nel database.
    pub fn key(self) -> &'static str {
        Self::ALL.iter().find(|(g, _)| *g == self).unwrap().1
    }

    pub fn from_key(key: &str) -> Option<Self> {
        Self::ALL.iter().find(|(_, k)| *k == key).map(|(g, _)| *g)
    }
}

#[derive(Debug, PartialEq, Eq)]
pub struct Book {
    /// Codice USFM, per esempio `GEN`.
    pub code: &'static str,
    /// Sigla OSIS, per esempio `Gen`.
    pub osis: &'static str,
    pub group: BookGroup,
    /// Sigla italiana per la tavola.
    pub abbreviation: &'static str,
    pub name: &'static str,
    /// Altri nomi con cui si trova nei file: italiano, inglese, latino, sigle.
    pub aliases: &'static [&'static str],
}

impl Book {
    pub fn by_code(code: &str) -> Option<&'static Book> {
        CANON.iter().find(|b| b.code.eq_ignore_ascii_case(code))
    }

    /// La posizione nel canone, da 0. Prima i 66 libri, poi i deuterocanonici.
    pub fn position(&self) -> usize {
        CANON.iter().position(|b| b.code == self.code).unwrap()
    }
}

use BookGroup::*;

macro_rules! canon {
    ($($code:literal $osis:literal $group:ident $abbr:literal $name:literal [$($alias:literal),* $(,)?];)*) => {
        /// I 66 libri nell'ordine consueto, poi i deuterocanonici.
        pub static CANON: &[Book] = &[$(Book {
            code: $code, osis: $osis, group: $group, abbreviation: $abbr, name: $name,
            aliases: &[$($alias),*],
        }),*];
    };
}

canon! {
    "GEN" "Gen" Pentateuch "Gen" "Genesi" ["Genesis", "Gn", "Ge", "1 Mosè", "1 Mose"];
    "EXO" "Exod" Pentateuch "Es" "Esodo" ["Exodus", "Ex", "Eso", "2 Mosè", "2 Mose"];
    "LEV" "Lev" Pentateuch "Lev" "Levitico" ["Leviticus", "Lv", "Le", "3 Mosè", "3 Mose"];
    "NUM" "Num" Pentateuch "Num" "Numeri" ["Numbers", "Numeri", "Nm", "Nu", "4 Mosè", "4 Mose"];
    "DEU" "Deut" Pentateuch "Dt" "Deuteronomio" ["Deuteronomy", "Deuteronomium", "De", "5 Mosè", "5 Mose"];
    "JOS" "Josh" History "Gs" "Giosuè" ["Joshua", "Iosue", "Gios", "Jos"];
    "JDG" "Judg" History "Gdc" "Giudici" ["Judges", "Iudices", "Giud", "Jdg"];
    "RUT" "Ruth" History "Rt" "Rut" ["Ruth", "Ru"];
    "1SA" "1Sam" History "1Sam" "1 Samuele" ["1 Samuel", "1 Sam", "1 Sa", "Primo Samuele", "I Samuele", "I Samuel"];
    "2SA" "2Sam" History "2Sam" "2 Samuele" ["2 Samuel", "2 Sam", "2 Sa", "Secondo Samuele", "II Samuele", "II Samuel"];
    "1KI" "1Kgs" History "1Re" "1 Re" ["1 Kings", "1 Kgs", "1 Ki", "Primo Re", "I Re", "I Kings"];
    "2KI" "2Kgs" History "2Re" "2 Re" ["2 Kings", "2 Kgs", "2 Ki", "Secondo Re", "II Re", "II Kings"];
    "1CH" "1Chr" History "1Cr" "1 Cronache" ["1 Chronicles", "1 Chr", "1 Ch", "1 Cron", "I Cronache", "I Chronicles"];
    "2CH" "2Chr" History "2Cr" "2 Cronache" ["2 Chronicles", "2 Chr", "2 Ch", "2 Cron", "II Cronache", "II Chronicles"];
    "EZR" "Ezra" History "Esd" "Esdra" ["Ezra", "Ezr"];
    "NEH" "Neh" History "Ne" "Neemia" ["Nehemiah", "Neh", "Nee"];
    "EST" "Esth" History "Est" "Ester" ["Esther", "Esth"];
    "JOB" "Job" Poetry "Gb" "Giobbe" ["Job", "Iob", "Gio b"];
    "PSA" "Ps" Poetry "Sal" "Salmi" ["Psalms", "Psalm", "Psalmi", "Salmo", "Ps", "Psa", "Sl"];
    "PRO" "Prov" Poetry "Pr" "Proverbi" ["Proverbs", "Proverbia", "Prov", "Prv"];
    "ECC" "Eccl" Poetry "Ec" "Ecclesiaste" ["Ecclesiastes", "Qoelet", "Qohelet", "Qo", "Eccl"];
    "SNG" "Song" Poetry "Ct" "Cantico dei cantici" ["Song of Solomon", "Song of Songs", "Cantico di Salomone", "Cantico", "Canticle of Canticles", "Canticum Canticorum", "Cant", "Song"];
    "ISA" "Isa" MajorProphets "Is" "Isaia" ["Isaiah", "Isaias", "Isa"];
    "JER" "Jer" MajorProphets "Ger" "Geremia" ["Jeremiah", "Ieremias", "Jer"];
    "LAM" "Lam" MajorProphets "Lam" "Lamentazioni" ["Lamentations", "Lamentationes", "La"];
    "EZK" "Ezek" MajorProphets "Ez" "Ezechiele" ["Ezekiel", "Ezechiel", "Ezek"];
    "DAN" "Dan" MajorProphets "Dan" "Daniele" ["Daniel", "Dn", "Da"];
    "HOS" "Hos" MinorProphets "Os" "Osea" ["Hosea", "Hos"];
    "JOL" "Joel" MinorProphets "Gl" "Gioele" ["Joel", "Gioe"];
    "AMO" "Amos" MinorProphets "Am" "Amos" ["Amo"];
    "OBA" "Obad" MinorProphets "Abd" "Abdia" ["Obadiah", "Obad", "Ob"];
    "JON" "Jonah" MinorProphets "Gio" "Giona" ["Jonah", "Jona", "Jon", "Gion"];
    "MIC" "Mic" MinorProphets "Mi" "Michea" ["Micah", "Mic", "Mich"];
    "NAM" "Nah" MinorProphets "Na" "Naum" ["Nahum", "Nah"];
    "HAB" "Hab" MinorProphets "Ab" "Abacuc" ["Habakkuk", "Habacuc", "Hab", "Abac"];
    "ZEP" "Zeph" MinorProphets "Sof" "Sofonia" ["Zephaniah", "Zeph", "Zep"];
    "HAG" "Hag" MinorProphets "Ag" "Aggeo" ["Haggai", "Hag"];
    "ZEC" "Zech" MinorProphets "Zc" "Zaccaria" ["Zechariah", "Zech", "Zac"];
    "MAL" "Mal" MinorProphets "Mal" "Malachia" ["Malachi", "Ml"];
    "MAT" "Matt" GospelsAndActs "Mt" "Matteo" ["Matthew", "Matthaeus", "Matt", "Vangelo di Matteo", "Vangelo secondo Matteo"];
    "MRK" "Mark" GospelsAndActs "Mc" "Marco" ["Mark", "Marcus", "Mar", "Mr", "Vangelo di Marco", "Vangelo secondo Marco"];
    "LUK" "Luke" GospelsAndActs "Lc" "Luca" ["Luke", "Lucas", "Luk", "Lu", "Vangelo di Luca", "Vangelo secondo Luca"];
    "JHN" "John" GospelsAndActs "Gv" "Giovanni" ["John", "Ioannes", "Joh", "Jn", "Vangelo di Giovanni", "Vangelo secondo Giovanni"];
    "ACT" "Acts" GospelsAndActs "At" "Atti" ["Acts", "Atti degli Apostoli", "Acts of the Apostles", "Act", "Ac"];
    "ROM" "Rom" Paul "Rm" "Romani" ["Romans", "Rom", "Ro"];
    "1CO" "1Cor" Paul "1Cor" "1 Corinzi" ["1 Corinthians", "1 Cor", "1 Co", "I Corinzi", "I Corinthians"];
    "2CO" "2Cor" Paul "2Cor" "2 Corinzi" ["2 Corinthians", "2 Cor", "2 Co", "II Corinzi", "II Corinthians"];
    "GAL" "Gal" Paul "Gal" "Galati" ["Galatians", "Ga"];
    "EPH" "Eph" Paul "Ef" "Efesini" ["Ephesians", "Eph", "Efe"];
    "PHP" "Phil" Paul "Fil" "Filippesi" ["Philippians", "Phil", "Php", "Flp", "Fl"];
    "COL" "Col" Paul "Col" "Colossesi" ["Colossians"];
    "1TH" "1Thess" Paul "1Ts" "1 Tessalonicesi" ["1 Thessalonians", "1 Thess", "1 Th", "1 Tess", "I Tessalonicesi", "I Thessalonians"];
    "2TH" "2Thess" Paul "2Ts" "2 Tessalonicesi" ["2 Thessalonians", "2 Thess", "2 Th", "2 Tess", "II Tessalonicesi", "II Thessalonians"];
    "1TI" "1Tim" Paul "1Tm" "1 Timoteo" ["1 Timothy", "1 Tim", "1 Ti", "I Timoteo", "I Timothy"];
    "2TI" "2Tim" Paul "2Tm" "2 Timoteo" ["2 Timothy", "2 Tim", "2 Ti", "II Timoteo", "II Timothy"];
    "TIT" "Titus" Paul "Tt" "Tito" ["Titus", "Tit"];
    "PHM" "Phlm" Paul "Fm" "Filemone" ["Philemon", "Phlm", "Phm", "Flm"];
    "HEB" "Heb" OtherLetters "Eb" "Ebrei" ["Hebrews", "Heb"];
    "JAS" "Jas" OtherLetters "Gc" "Giacomo" ["James", "Jas", "Jam", "Giac"];
    "1PE" "1Pet" OtherLetters "1Pt" "1 Pietro" ["1 Peter", "1 Pet", "1 Pe", "I Pietro", "I Peter"];
    "2PE" "2Pet" OtherLetters "2Pt" "2 Pietro" ["2 Peter", "2 Pet", "2 Pe", "II Pietro", "II Peter"];
    "1JN" "1John" OtherLetters "1Gv" "1 Giovanni" ["1 John", "1 Jn", "1 Jo", "I Giovanni", "I John"];
    "2JN" "2John" OtherLetters "2Gv" "2 Giovanni" ["2 John", "2 Jn", "2 Jo", "II Giovanni", "II John"];
    "3JN" "3John" OtherLetters "3Gv" "3 Giovanni" ["3 John", "3 Jn", "3 Jo", "III Giovanni", "III John"];
    "JUD" "Jude" OtherLetters "Gd" "Giuda" ["Jude", "Iuda"];
    "REV" "Rev" OtherLetters "Ap" "Apocalisse" ["Revelation", "Revelation of John", "Apocalypse", "Apocalypsis", "Rivelazione", "Apoc", "Re v"];
    "TOB" "Tob" History "Tb" "Tobia" ["Tobit", "Tobias"];
    "JDT" "Jdt" History "Gdt" "Giuditta" ["Judith", "Iudith"];
    "ESG" "EsthGr" History "EstG" "Ester greco" ["Esther Greek", "Greek Esther", "Additions to Esther", "AddEsth"];
    "WIS" "Wis" Poetry "Sap" "Sapienza" ["Wisdom", "Wisdom of Solomon", "Sapienza di Salomone"];
    "SIR" "Sir" Poetry "Sir" "Siracide" ["Sirach", "Ecclesiasticus", "Ecclesiastico"];
    "BAR" "Bar" MajorProphets "Bar" "Baruc" ["Baruch"];
    "LJE" "EpJer" MajorProphets "LGer" "Lettera di Geremia" ["Letter of Jeremiah", "Epistle of Jeremiah"];
    "S3Y" "PrAzar" MajorProphets "Az" "Preghiera di Azaria" ["Prayer of Azariah", "Song of the Three Young Men", "Song of the Three Holy Children"];
    "SUS" "Sus" MajorProphets "Sus" "Susanna" [];
    "BEL" "Bel" MajorProphets "Bel" "Bel e il drago" ["Bel and the Dragon"];
    "DAG" "DanGr" MajorProphets "DanG" "Daniele greco" ["Daniel Greek", "Greek Daniel"];
    "1MA" "1Macc" History "1Mac" "1 Maccabei" ["1 Maccabees", "1 Macc", "I Maccabei", "I Maccabees"];
    "2MA" "2Macc" History "2Mac" "2 Maccabei" ["2 Maccabees", "2 Macc", "II Maccabei", "II Maccabees"];
    "3MA" "3Macc" History "3Mac" "3 Maccabei" ["3 Maccabees", "3 Macc"];
    "4MA" "4Macc" History "4Mac" "4 Maccabei" ["4 Maccabees", "4 Macc"];
    "1ES" "1Esd" History "1Esd" "1 Esdra" ["1 Esdras"];
    "2ES" "2Esd" History "2Esd" "2 Esdra" ["2 Esdras", "4 Esdra", "4 Ezra"];
    "MAN" "PrMan" Poetry "Man" "Preghiera di Manasse" ["Prayer of Manasseh", "Prayer of Manasses"];
    "PS2" "AddPs" Poetry "S151" "Salmo 151" ["Psalm 151"];
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fold;
    use std::collections::HashMap;

    #[test]
    fn sixty_six_books_then_deuterocanonicals() {
        assert_eq!(CANON[0].code, "GEN");
        assert_eq!(CANON[38].code, "MAL");
        assert_eq!(CANON[39].code, "MAT");
        assert_eq!(CANON[65].code, "REV");
        assert_eq!(CANON[66].code, "TOB");
    }

    #[test]
    fn codes_and_names_are_unambiguous() {
        let mut seen: HashMap<String, &str> = HashMap::new();
        for book in CANON {
            let names = [book.name, book.abbreviation, book.osis, book.code];
            for name in names.iter().chain(book.aliases) {
                let key = fold(name).replace(' ', "");
                if let Some(other) = seen.insert(key.clone(), book.code) {
                    assert_eq!(other, book.code, "{key} indica due libri");
                }
            }
        }
    }

    #[test]
    fn groups_survive_the_database() {
        for book in CANON {
            assert_eq!(BookGroup::from_key(book.group.key()), Some(book.group));
        }
    }
}
