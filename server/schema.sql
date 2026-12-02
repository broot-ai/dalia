-- Схема базы D1 для аккаунтов DALIA.
-- Применить: npx wrangler d1 execute dalia --remote --file=schema.sql
CREATE TABLE IF NOT EXISTS users (
  id         TEXT PRIMARY KEY,
  email      TEXT NOT NULL UNIQUE,
  pass_hash  TEXT NOT NULL,           -- PBKDF2-SHA256, base64
  pass_salt  TEXT NOT NULL,           -- 16 случайных байт, base64
  iterations INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash TEXT PRIMARY KEY,        -- SHA-256 от токена; сам токен на сервере не хранится
  user_id    TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS sessions_user ON sessions(user_id);
CREATE TABLE IF NOT EXISTS progress (
  user_id    TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  data       TEXT NOT NULL,           -- JSON прогресса
  saved_at   INTEGER NOT NULL,        -- время сохранения на устройстве
  updated_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS attempts (
  key        TEXT PRIMARY KEY,        -- «login:<email>» или «ip:<адрес>»
  count      INTEGER NOT NULL,
  window_start INTEGER NOT NULL
);
