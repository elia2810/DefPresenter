CREATE TABLE songs (
    id         INTEGER PRIMARY KEY,
    title      TEXT    NOT NULL,
    -- Titolo senza accenti e minuscolo: ordine alfabetico e doppioni.
    title_key  TEXT    NOT NULL,
    author     TEXT    NOT NULL DEFAULT '',
    text       TEXT    NOT NULL,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
);
CREATE INDEX songs_title_key ON songs (title_key);

CREATE VIRTUAL TABLE songs_fts USING fts5 (
    title, author, text,
    content = 'songs',
    content_rowid = 'id',
    tokenize = 'unicode61 remove_diacritics 2',
    prefix = '2 3'
);
CREATE TRIGGER songs_insert AFTER INSERT ON songs BEGIN
    INSERT INTO songs_fts (rowid, title, author, text)
    VALUES (new.id, new.title, new.author, new.text);
END;
CREATE TRIGGER songs_delete AFTER DELETE ON songs BEGIN
    INSERT INTO songs_fts (songs_fts, rowid, title, author, text)
    VALUES ('delete', old.id, old.title, old.author, old.text);
END;
CREATE TRIGGER songs_update AFTER UPDATE OF title, author, text ON songs BEGIN
    INSERT INTO songs_fts (songs_fts, rowid, title, author, text)
    VALUES ('delete', old.id, old.title, old.author, old.text);
    INSERT INTO songs_fts (rowid, title, author, text)
    VALUES (new.id, new.title, new.author, new.text);
END;

CREATE TABLE bibles (
    id           INTEGER PRIMARY KEY,
    name         TEXT NOT NULL,
    abbreviation TEXT NOT NULL DEFAULT '',
    language     TEXT NOT NULL DEFAULT '',
    source_file  TEXT NOT NULL DEFAULT ''
);

CREATE TABLE bible_books (
    id           INTEGER PRIMARY KEY,
    bible_id     INTEGER NOT NULL REFERENCES bibles (id) ON DELETE CASCADE,
    -- Codice standard, oppure vuoto se il libro non è stato riconosciuto.
    code         TEXT    NOT NULL DEFAULT '',
    name         TEXT    NOT NULL,
    abbreviation TEXT    NOT NULL,
    book_group   TEXT,
    position     INTEGER NOT NULL,
    UNIQUE (bible_id, position)
);

CREATE TABLE bible_verses (
    book_id    INTEGER NOT NULL REFERENCES bible_books (id) ON DELETE CASCADE,
    chapter    INTEGER NOT NULL,
    verse      INTEGER NOT NULL,
    -- Diverso da verse quando la traduzione unisce più versetti, come 1-2.
    last_verse INTEGER NOT NULL,
    text       TEXT    NOT NULL,
    PRIMARY KEY (book_id, chapter, verse)
) WITHOUT ROWID;

CREATE TABLE settings (
    key   TEXT PRIMARY KEY,
    value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE devices (
    id         TEXT    PRIMARY KEY,
    name       TEXT    NOT NULL,
    kind       TEXT    NOT NULL,
    permission TEXT    NOT NULL DEFAULT 'viewer',
    -- Solo l'impronta: il token vero lo conosce soltanto il telefono.
    token_hash TEXT,
    last_seen  INTEGER NOT NULL
) WITHOUT ROWID;
