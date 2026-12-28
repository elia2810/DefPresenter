-- L'id del tema scelto per questo canto o per questa categoria. I temi stanno nelle
-- impostazioni: senza una scelta, o se il tema non c'è più, vale quello solito.
ALTER TABLE songs ADD COLUMN theme TEXT;
ALTER TABLE categories ADD COLUMN theme TEXT;
