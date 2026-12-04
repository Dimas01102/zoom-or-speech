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
