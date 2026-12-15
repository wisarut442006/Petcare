-- =====================================================================
-- 012 — Let the app's login role switch to petcare_tenant on PostgreSQL 16+ when it is not a superuser
-- (e.g. Supabase's "postgres"). Idempotent.
--
-- Since PostgreSQL 16 a role created by a non-superuser is granted back to its creator with ADMIN
-- but without SET, so migration 002's check ("already a member") passed while
-- set_config('role', 'petcare_tenant', true) — used for every clinic-scoped request — was refused.
-- Superusers (local development) are not affected.
-- =====================================================================
DO $$
BEGIN
  IF current_setting('server_version_num')::int >= 160000
     AND NOT (SELECT rolsuper FROM pg_roles WHERE rolname = current_user)
     AND NOT pg_has_role(current_user, 'petcare_tenant', 'SET') THEN
    EXECUTE format('GRANT petcare_tenant TO %I WITH SET TRUE, INHERIT FALSE', current_user);
  END IF;
END $$;
