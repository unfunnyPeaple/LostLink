CREATE TABLE IF NOT EXISTS users (
    id            TEXT PRIMARY KEY,
    email         TEXT NOT NULL UNIQUE COLLATE NOCASE,
    password_hash TEXT NOT NULL,
    display_name  TEXT NOT NULL,
    user_role     TEXT NOT NULL DEFAULT 'USER' CHECK (user_role IN ('ADMIN', 'USER')),
    is_blocked    INTEGER NOT NULL DEFAULT 0 CHECK (is_blocked IN (0, 1)),
    created_at    TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS categories (
                                          code TEXT PRIMARY KEY,
                                          name TEXT NOT NULL UNIQUE COLLATE NOCASE
);

INSERT INTO categories (code, name)
SELECT column1, column2 FROM (VALUES
                                  ('ELECTRONICS', 'Elektronika'),
                                  ('DOCUMENTS',   'Dokumenty'),
                                  ('KEYS',        'Klucze'),
                                  ('WALLETS',     'Portfele'),
                                  ('BAGS',        'Torby i plecaki'),
                                  ('CLOTHES',     'Ubrania'),
                                  ('ANIMALS',     'Zwierzęta'),
                                  ('OTHER',       'Inne')
                             )
WHERE NOT EXISTS (SELECT 1 FROM categories);

CREATE TABLE IF NOT EXISTS listings (
    id          TEXT PRIMARY KEY,
    type        TEXT NOT NULL CHECK (type IN ('LOST', 'FOUND')),
    status      TEXT NOT NULL CHECK (status IN ('ACTIVE', 'PICKUP', 'RETURNED')),
    category    TEXT NOT NULL REFERENCES categories(code),
    title       TEXT NOT NULL,
    location    TEXT NOT NULL,
    date        TEXT NOT NULL,
    description TEXT NOT NULL,
    author_id   TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    photo       TEXT,
    latitude    REAL CHECK (latitude BETWEEN -90 AND 90),
    longitude   REAL CHECK (longitude BETWEEN -180 AND 180),
    contact     TEXT NOT NULL,
    hidden_by_admin INTEGER NOT NULL DEFAULT 0 CHECK (hidden_by_admin IN (0, 1)),
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL,
    CHECK ((latitude IS NULL) = (longitude IS NULL))
);

CREATE TABLE IF NOT EXISTS abuse_reports (
                                             id          TEXT PRIMARY KEY,
                                             listing_id  TEXT NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
    reporter_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reason      TEXT NOT NULL CHECK (reason IN ('SPAM', 'OFFENSIVE', 'FAKE', 'PERSONAL_DATA', 'OTHER')),
    comment     TEXT,
    status      TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED')),
    handled_by  TEXT REFERENCES users(id) ON DELETE SET NULL,
    handled_at  TEXT,
    admin_note  TEXT,
    created_at  TEXT NOT NULL,
    UNIQUE (listing_id, reporter_id)
    );