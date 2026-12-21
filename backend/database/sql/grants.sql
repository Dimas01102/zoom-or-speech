SET search_path TO public;

-- Jalankan bagian ini jika role belum ada
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'svc_lansia') THEN
        CREATE ROLE svc_lansia LOGIN PASSWORD '123';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'svc_admin') THEN
        CREATE ROLE svc_admin LOGIN PASSWORD '123';
    END IF;
END
$$;

-- Least privilege: tidak ada CREATE/DROP/ALTER pada schema public
REVOKE ALL ON SCHEMA public FROM svc_lansia, svc_admin;
GRANT USAGE ON SCHEMA public TO svc_lansia, svc_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO svc_lansia, svc_admin;

-- Bersihkan privilege lama sebelum set ulang (opsional tapi rapi)
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM svc_lansia, svc_admin;

-- user (sinkronisasi login/profil mobile via svc_lansia; manajemen penuh di admin via svc_admin)
GRANT SELECT, INSERT, UPDATE ON "user" TO svc_lansia;
GRANT SELECT, INSERT, UPDATE, DELETE ON "user" TO svc_admin;

-- admin (khusus panel admin / backend)
GRANT SELECT, INSERT, UPDATE, DELETE ON admin TO svc_admin;

-- konten (mobile read-only via svc_lansia; CRUD penuh di Filament via svc_admin)
GRANT SELECT ON konten TO svc_lansia;
GRANT SELECT, INSERT, UPDATE, DELETE ON konten TO svc_admin;

-- history (mobile baca/tambah/hapus riwayat sendiri via svc_lansia; admin pantau/kelola via svc_admin)
GRANT SELECT, INSERT, DELETE ON history TO svc_lansia;
GRANT SELECT, INSERT, UPDATE, DELETE ON history TO svc_admin;

-- user_setting (mobile baca/tambah/ubah pengaturan via svc_lansia; admin baca/ubah/hapus via svc_admin)
GRANT SELECT, INSERT, UPDATE, DELETE ON user_setting TO svc_lansia;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_setting TO svc_admin;

-- usage_logs (mobile kirim log via svc_lansia — butuh SELECT untuk RETURNING id_usage; admin baca/bersihkan log via svc_admin)
GRANT SELECT, INSERT ON usage_logs TO svc_lansia;
GRANT SELECT, DELETE ON usage_logs TO svc_admin;

-- service_credentials (hanya diakses backend/admin)
GRANT SELECT, INSERT, UPDATE, DELETE ON service_credentials TO svc_admin;

-- tabel session & cache Laravel (agar tidak ikut terblokir oleh REVOKE ALL)
GRANT SELECT, INSERT, UPDATE, DELETE ON sessions, cache, cache_locks TO svc_admin, svc_lansia;

-- Pastikan semua sequence di schema public bisa dipakai saat INSERT
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO svc_lansia, svc_admin;