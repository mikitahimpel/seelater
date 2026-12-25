-- `chromium` joins devices.kind; a CHECK only changes by rebuilding `devices`, and dropping it
-- cascades into its children. Their rows are copied to keep_* tables first, put back, then dropped.
DROP TABLE IF EXISTS keep_open_tabs;
DROP TABLE IF EXISTS keep_commands;
DROP TABLE IF EXISTS keep_api_tokens;
DROP TABLE IF EXISTS keep_device_pairings;
DROP TABLE IF EXISTS keep_link_sources;

CREATE TABLE keep_open_tabs AS
  SELECT id, device_id, url, title, opened_at, last_seen_at, user_id, last_active_at, window_id,
    window_name, favicon_url, space_name, space_color
  FROM open_tabs;
CREATE TABLE keep_commands AS
  SELECT id, device_id, kind, payload, status, created_at, completed_at, user_id FROM commands;
CREATE TABLE keep_api_tokens AS
  SELECT id, user_id, device_id, name, hash, created_at, revoked_at, last_used_at FROM api_tokens;
CREATE TABLE keep_device_pairings AS
  SELECT code_hash, device_id, expires_at, claimed_at, user_id FROM device_pairings;
CREATE TABLE keep_link_sources AS
  SELECT id, source_device_id, updated_at FROM links WHERE source_device_id IS NOT NULL;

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

INSERT INTO devices_v2 (
  id, name, kind, created_at, tabs_taken_at, last_save_at, last_save_link_id, user_id,
  tabs_window_start, tabs_window_count, mode
)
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

INSERT OR IGNORE INTO open_tabs (
  id, device_id, url, title, opened_at, last_seen_at, user_id, last_active_at, window_id,
  window_name, favicon_url, space_name, space_color
)
  SELECT id, device_id, url, title, opened_at, last_seen_at, user_id, last_active_at, window_id,
    window_name, favicon_url, space_name, space_color
  FROM keep_open_tabs;
INSERT OR IGNORE INTO commands (
  id, device_id, kind, payload, status, created_at, completed_at, user_id
)
  SELECT id, device_id, kind, payload, status, created_at, completed_at, user_id
  FROM keep_commands;
INSERT OR IGNORE INTO api_tokens (
  id, user_id, device_id, name, hash, created_at, revoked_at, last_used_at
)
  SELECT id, user_id, device_id, name, hash, created_at, revoked_at, last_used_at
  FROM keep_api_tokens;

UPDATE device_pairings SET device_id = (
  SELECT device_id FROM keep_device_pairings
  WHERE keep_device_pairings.code_hash = device_pairings.code_hash
)
WHERE device_id IS NULL AND code_hash IN (SELECT code_hash FROM keep_device_pairings);

-- The SET NULL on links fires links_touch_after_update, so updated_at is put back with the source.
UPDATE links SET source_device_id = (
  SELECT source_device_id FROM keep_link_sources WHERE keep_link_sources.id = links.id
)
WHERE source_device_id IS NULL AND id IN (SELECT id FROM keep_link_sources);
UPDATE links SET updated_at = (
  SELECT updated_at FROM keep_link_sources WHERE keep_link_sources.id = links.id
)
WHERE id IN (SELECT id FROM keep_link_sources);

DROP TABLE keep_open_tabs;
DROP TABLE keep_commands;
DROP TABLE keep_api_tokens;
DROP TABLE keep_device_pairings;
DROP TABLE keep_link_sources;
