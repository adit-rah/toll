-- Everything the post office keeps. There is no column for who sent a note, and no time finer than
-- it needs: a note's end to 6 hours, a box's last opening to a week, a count to a day.
-- WITHOUT ROWID: a hidden row number would show which box was written to last.
CREATE TABLE IF NOT EXISTS boxes (
  number  TEXT PRIMARY KEY,   -- worked out from the key, so nobody else can ever claim it
  key     TEXT NOT NULL,      -- the owner's signing key: only that phone opens, empties and closes it
  alert   TEXT,               -- where Apple delivers a notification
  widget  TEXT,               -- where Apple delivers a widget refresh
  passes  TEXT NOT NULL,      -- hashes of the write passes, as a JSON list
  until   TEXT NOT NULL DEFAULT '{}', -- for a waiting link's pass, its hash and the day it stops, as a JSON object
  version INTEGER NOT NULL,   -- one more with each change: a change to an older one is refused
  week    INTEGER NOT NULL,   -- when the owner last came by
  bare    INTEGER,            -- the day its last pass went, while it has none
  -- How far the owner's clock is from UTC, in minutes, for the hours held notes are given out at. A
  -- newly said one counts from the next UTC day, so nobody can move an hour under a note.
  zone    INTEGER NOT NULL DEFAULT 0,
  newzone INTEGER NOT NULL DEFAULT 0,
  zoneday INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS counts (
  box  TEXT NOT NULL,
  pass TEXT NOT NULL,
  hour INTEGER NOT NULL,      -- kept a day, for the two limits on each pass
  n    INTEGER NOT NULL,
  PRIMARY KEY (box, pass, hour)
) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS notes (
  box     TEXT NOT NULL,
  hash    TEXT NOT NULL,      -- of the sealed bytes: how the owner says it has them
  note    TEXT NOT NULL,      -- 1,024 sealed bytes
  seq     INTEGER NOT NULL,   -- order among this box's waiting notes, and no other's
  expires INTEGER NOT NULL,
  ready   INTEGER NOT NULL DEFAULT 0,  -- a held note isn't given out before this. It has no `seq`
  PRIMARY KEY (box, hash)
) WITHOUT ROWID;
-- What has been left, kept as long as a note could be, collected or not. So the answer to the same
-- note sent again is the same either way, and tells the sender nothing about the owner.
CREATE TABLE IF NOT EXISTS sent (
  box     TEXT NOT NULL,
  hash    TEXT NOT NULL,
  expires INTEGER NOT NULL,
  PRIMARY KEY (box, hash)
) WITHOUT ROWID;
-- The hash of every pass its owner cancelled: none is ever good again for that box. A person's is kept
-- while the box is there and 400 days after, at most 500 a box; a link's until the link would have
-- ended by itself.
CREATE TABLE IF NOT EXISTS cancelled (
  box  TEXT NOT NULL,
  hash TEXT NOT NULL,
  week INTEGER NOT NULL,      -- when it was cancelled, or when the box was erased
  was  INTEGER NOT NULL,      -- 1 if the box had it: those are the last to be dropped
  ends INTEGER,               -- a link's pass: the day the link ends. Null for a person's
  seq  INTEGER NOT NULL,      -- order among this box's, and no other's
  PRIMARY KEY (box, hash)
) WITHOUT ROWID;
-- Which of its owner's iPhones holds each box: a random mark that iPhone made for this box alone.
-- Kept as long as cancelled passes are, so a box made again is still held.
CREATE TABLE IF NOT EXISTS holders (
  box  TEXT PRIMARY KEY,
  mark TEXT NOT NULL,
  week INTEGER NOT NULL       -- when it was last moved, or when the box was erased
) WITHOUT ROWID;
-- A hash of each closed box's number, for 400 days, so an old copy of a call can't bring it back.
CREATE TABLE IF NOT EXISTS closed (
  hash TEXT PRIMARY KEY,
  week INTEGER NOT NULL
) WITHOUT ROWID;
-- Calls taken and turned away each day, by everyone together: the ceiling, and what the watch reads.
CREATE TABLE IF NOT EXISTS meter (
  day    INTEGER PRIMARY KEY,
  taken  INTEGER NOT NULL,
  turned INTEGER NOT NULL
);
-- The watch's own: what it saw at its last look, and when it last sent each alarm.
CREATE TABLE IF NOT EXISTS watched (
  what   TEXT PRIMARY KEY,
  at     INTEGER NOT NULL,
  taken  INTEGER NOT NULL,
  turned INTEGER NOT NULL
) WITHOUT ROWID;
