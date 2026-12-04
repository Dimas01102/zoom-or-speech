-- docker_grants_mirror_lokal.sql
-- Menyamakan hak akses database DOCKER dengan database LOKAL (PostgreSQL 18, port 5433),
-- berdasarkan matriks has_table_privilege dari pgAdmin.
--
-- CATATAN:
-- * Hanya untuk lingkungan Docker di laptop ini. TIDAK menggantikan database/sql/grants.sql di repo.
-- * Tidak mengubah kode, model, atau koneksi aplikasi.
-- * Untuk kembali ke versi grants.sql tim: jalankan ulang database/sql/grants.sql.

SET search_path TO public;

REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM svc_lansia, svc_admin;

-- admin
GRANT SELECT, INSERT, UPDATE, DELETE ON admin TO svc_admin;

-- history
GRANT SELECT, INSERT, DELETE ON history TO svc_lansia;
GRANT SELECT ON history TO svc_admin;

-- konten
GRANT SELECT ON konten TO svc_lansia;
GRANT SELECT, INSERT, UPDATE, DELETE ON konten TO svc_admin;

-- service_credentials
GRANT SELECT, UPDATE ON service_credentials TO svc_admin;

-- usage_logs
GRANT SELECT, INSERT ON usage_logs TO svc_lansia;
GRANT SELECT, INSERT, DELETE ON usage_logs TO svc_admin;

-- user
GRANT SELECT, INSERT, UPDATE ON "user" TO svc_lansia;
GRANT SELECT, UPDATE, DELETE ON "user" TO svc_admin;

-- user_setting
GRANT SELECT, INSERT, UPDATE ON user_setting TO svc_lansia;
GRANT SELECT, UPDATE ON user_setting TO svc_admin;

-- sequence (sama seperti grants.sql)
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO svc_lansia, svc_admin;
