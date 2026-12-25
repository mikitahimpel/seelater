-- A Chromium browser (Chrome, Edge, Brave) is a device kind of its own: `chromium`. A CHECK can
-- only change by rebuilding `devices`, and dropping it would delete the rows of every table that
-- references it (ON DELETE CASCADE) or null their reference (SET NULL). Those rows are copied out
-- first and put back afterwards (`INSERT OR IGNORE` and `UPDATE` only fill what is missing).
CREATE TABLE IF NOT EXISTS keep_open_tabs AS SELECT * FROM open_tabs;
CREATE TABLE IF NOT EXISTS keep_commands AS SELECT * FROM commands;
CREATE TABLE IF NOT EXISTS keep_api_tokens AS SELECT * FROM api_tokens;
CREATE TABLE IF NOT EXISTS keep_device_pairings AS SELECT * FROM device_pairings;
CREATE TABLE IF NOT EXISTS keep_link_sources AS
  SELECT id, source_device_id FROM links WHERE source_device_id IS NOT NULL;

CREATE TABLE devices_v2 (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('zen', 'chromium', 'ios', 'mac-agent')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  tabs_taken_at TEXT,
  last_save_at TEXT,
  last_save_link_id TEXT,
  user_id TEXT REFERENCES users (id) ON DELETE CASCADE,
  tabs_window_start INTEGER,
  tabs_window_count INTEGER NOT NULL DEFAULT 0,
  mode TEXT NOT NULL DEFAULT 'view' CHECK (mode IN ('view', 'control'))
);

INSERT INTO devices_v2
  SELECT id, name, kind, created_at, tabs_taken_at, last_save_at, last_save_link_id, user_id,
    tabs_window_start, tabs_window_count, mode
  FROM devices;

DROP TABLE devices;
ALTER TABLE devices_v2 RENAME TO devices;

CREATE TRIGGER devices_user_required_insert BEFORE INSERT ON devices
WHEN new.user_id IS NULL BEGIN
  SELECT RAISE(ABORT, 'devices.user_id is required');
END;

CREATE TRIGGER devices_user_required_update BEFORE UPDATE OF user_id ON devices
WHEN new.user_id IS NULL BEGIN
  SELECT RAISE(ABORT, 'devices.user_id is required');
END;

CREATE INDEX devices_user_id_idx ON devices (user_id, created_at);

INSERT OR IGNORE INTO open_tabs SELECT * FROM keep_open_tabs;
INSERT OR IGNORE INTO commands SELECT * FROM keep_commands;
INSERT OR IGNORE INTO api_tokens SELECT * FROM keep_api_tokens;
UPDATE device_pairings SET device_id = (
  SELECT device_id FROM keep_device_pairings WHERE keep_device_pairings.code_hash = device_pairings.code_hash
) WHERE device_id IS NULL AND code_hash IN (SELECT code_hash FROM keep_device_pairings);
UPDATE links SET source_device_id = (
  SELECT source_device_id FROM keep_link_sources WHERE keep_link_sources.id = links.id
) WHERE id IN (SELECT id FROM keep_link_sources) AND source_device_id IS NULL;

DROP TABLE keep_open_tabs;
DROP TABLE keep_commands;
DROP TABLE keep_api_tokens;
DROP TABLE keep_device_pairings;
DROP TABLE keep_link_sources;
