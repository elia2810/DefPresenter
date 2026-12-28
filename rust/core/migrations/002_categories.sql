CREATE TABLE categories (
    -- L'elenco segue l'ordine in cui sono nate.
    id       INTEGER PRIMARY KEY,
    name     TEXT    NOT NULL,
    -- Nome senza accenti e minuscolo: due categorie non possono chiamarsi uguale.
    name_key TEXT    NOT NULL UNIQUE,
    -- Un numero da 0 in su. A quale tinta corrisponde lo decide l'interfaccia.
    color    INTEGER NOT NULL
);

CREATE TABLE song_categories (
    song_id     INTEGER NOT NULL REFERENCES songs (id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories (id) ON DELETE CASCADE,
    PRIMARY KEY (song_id, category_id)
) WITHOUT ROWID;
CREATE INDEX song_categories_category ON song_categories (category_id);

-- I canti in scaletta. Ognuno ci sta una volta sola.
CREATE TABLE setlist (
    song_id  INTEGER PRIMARY KEY REFERENCES songs (id) ON DELETE CASCADE,
    position INTEGER NOT NULL
);
