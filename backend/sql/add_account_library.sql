-- Reviewed additive upgrade. Apply only through a separately authorized deployment.
BEGIN;
CREATE TABLE IF NOT EXISTS account_preferences (
 user_id UUID PRIMARY KEY REFERENCES users(id),
 favorites JSON NOT NULL DEFAULT '[]', interests JSON NOT NULL DEFAULT '[]',
 pace VARCHAR(20) NOT NULL DEFAULT 'Balanced', revision INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS account_trip_entries (
 user_id UUID NOT NULL REFERENCES users(id), trip_id VARCHAR(100) NOT NULL,
 state VARCHAR(20) NOT NULL DEFAULT 'active', title VARCHAR(160), payload JSON,
 revision INTEGER NOT NULL DEFAULT 0, copied_from VARCHAR(100),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (user_id, trip_id),
 CONSTRAINT ck_account_trip_state CHECK (state IN ('active','archived','deleted'))
);
-- PostgreSQL private API boundary. Local JWTs are verified by FastAPI, not auth.uid().
-- API clients must never bypass those owner checks through Supabase's Data API.
ALTER TABLE public.account_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.account_trip_entries ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.account_preferences, public.account_trip_entries FROM PUBLIC;
DO $private_library$
DECLARE api_role text;
BEGIN
 FOR api_role IN SELECT rolname FROM pg_roles WHERE rolname IN ('anon', 'authenticated') LOOP
  EXECUTE format('REVOKE ALL ON TABLE public.account_preferences, public.account_trip_entries FROM %I', api_role);
 END LOOP;
END
$private_library$;
COMMIT;
