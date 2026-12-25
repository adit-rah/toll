-- Everything the post office keeps. There is no column for who sent a note, and no time finer than
-- it needs: a note's end to 6 hours, a box's last opening to a week, a count to a day.
CREATE TABLE IF NOT EXISTS boxes (
  number TEXT PRIMARY KEY,
  key    TEXT NOT NULL,     -- the owner's signing key, so only that phone opens, empties and closes it
  alert  TEXT,              -- where Apple delivers a notification
  widget TEXT,              -- where Apple delivers a widget refresh
  week   INTEGER NOT NULL   -- when the owner last came by
);
CREATE TABLE IF NOT EXISTS passes (
  box  TEXT NOT NULL,
  pass TEXT NOT NULL,       -- a hash of a write pass
  PRIMARY KEY (box, pass)
);
CREATE TABLE IF NOT EXISTS counts (
  box  TEXT NOT NULL,
  pass TEXT NOT NULL,
  day  INTEGER NOT NULL,
  n    INTEGER NOT NULL,
  PRIMARY KEY (box, pass, day)
);
CREATE TABLE IF NOT EXISTS notes (
  box     TEXT NOT NULL,
  note    TEXT NOT NULL,    -- 1,024 sealed bytes
  hash    TEXT NOT NULL,    -- of those bytes: how the owner says it has them
  expires INTEGER NOT NULL,
  PRIMARY KEY (box, hash)
);
