-- Sign in with Google in the iPhone app: a Google sign-in started by the app ends in no web
-- session but in a one-time handoff code for the app's callback URL. The app trades the code and
-- its PKCE verifier for a device token (`POST /auth/google/exchange`). A row lives for two minutes
-- and is taken once with `DELETE ... RETURNING`; only the code's hash is kept. Expired rows are
-- deleted on each new write.
CREATE TABLE google_app_handoffs (
  -- SHA-256 (hex) of the handoff code.
  code_hash TEXT PRIMARY KEY,
  -- The user the Google account signed in as.
  user_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  -- The S256 challenge the app started the flow with.
  code_challenge TEXT NOT NULL,
  -- Epoch milliseconds.
  expires_at INTEGER NOT NULL
) WITHOUT ROWID;

CREATE INDEX google_app_handoffs_user_id_idx ON google_app_handoffs (user_id);
