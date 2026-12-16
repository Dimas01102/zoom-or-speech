<?php

namespace Tests\Feature\Security;

use Tests\Support\ChecksPrivileges;
use Tests\TestCase;

/**
 * "Apakah hak akses database CUKUP untuk menjalankan fitur?"  Daftar di bawah diturunkan dari kode:
 * model yang memakai koneksi pgsql_lansia (History, UserSetting, UsageLog, guard user) dan pgsql_admin
 * (User, Admin, Konten, ServiceCredential). Kalau test di sini GAGAL, fitur panel/API terkait akan
 * error "permission denied for table ..." di lingkungan Anda: sesuaikan grants.sql / docker_grants_mirror_lokal.sql.
 */
class AppRequiredPrivilegesTest extends TestCase
{
    use ChecksPrivileges;

    public static function dibutuhkan(): array
    {
        return [
            // ---- svc_lansia (API mobile + model History/UserSetting/UsageLog dipakai juga oleh panel admin)
            'API: guard membaca user' => ['svc_lansia', 'user', 'SELECT'],
            'API: guard membuat user' => ['svc_lansia', 'user', 'INSERT'],
            'API: guard melengkapi data user' => ['svc_lansia', 'user', 'UPDATE'],
            'API: baca konten tutorial' => ['svc_lansia', 'konten', 'SELECT'],
            'API: simpan riwayat' => ['svc_lansia', 'history', 'INSERT'],
            'API: baca riwayat' => ['svc_lansia', 'history', 'SELECT'],
            'API: hapus riwayat' => ['svc_lansia', 'history', 'DELETE'],
            'API: baca pengaturan' => ['svc_lansia', 'user_setting', 'SELECT'],
            'API: buat pengaturan default' => ['svc_lansia', 'user_setting', 'INSERT'],
            'API: ubah pengaturan' => ['svc_lansia', 'user_setting', 'UPDATE'],
            'AuditLogger: tulis log' => ['svc_lansia', 'usage_logs', 'INSERT'],
            'Panel: daftar & widget log (model UsageLog memakai pgsql_lansia)' => ['svc_lansia', 'usage_logs', 'SELECT'],
            'Panel: hapus log (UsageLog::delete memakai pgsql_lansia)' => ['svc_lansia', 'usage_logs', 'DELETE'],
            'Panel: hapus pengaturan pengguna (UserSetting::delete memakai pgsql_lansia)' => ['svc_lansia', 'user_setting', 'DELETE'],
            // ---- svc_admin (panel admin)
            'Panel: kelola admin' => ['svc_admin', 'admin', 'SELECT'],
            'Panel: tambah admin' => ['svc_admin', 'admin', 'INSERT'],
            'Panel: ubah admin' => ['svc_admin', 'admin', 'UPDATE'],
            'Panel: hapus admin' => ['svc_admin', 'admin', 'DELETE'],
            'Panel: baca konten' => ['svc_admin', 'konten', 'SELECT'],
            'Panel: tambah konten' => ['svc_admin', 'konten', 'INSERT'],
            'Panel: ubah konten' => ['svc_admin', 'konten', 'UPDATE'],
            'Panel: hapus konten' => ['svc_admin', 'konten', 'DELETE'],
            'Panel: baca pengguna' => ['svc_admin', 'user', 'SELECT'],
            'Panel: hapus pengguna' => ['svc_admin', 'user', 'DELETE'],
            'Panel: baca kredensial layanan' => ['svc_admin', 'service_credentials', 'SELECT'],
            'Panel: perbarui status kredensial' => ['svc_admin', 'service_credentials', 'UPDATE'],
        ];
    }

    /** @dataProvider dibutuhkan */
    public function test_RP01_hak_akses_cukup_untuk_fitur(string $role, string $tabel, string $hak): void
    {
        $this->assertTrue($this->hasPrivilege($role, $tabel, $hak),
            "$role tidak punya $hak pada $tabel -> fitur terkait akan 'permission denied'.");
    }

    public static function relasiPanel(): array
    {
        return [
            'Riwayat memuat nama pengguna (History->user memakai pgsql_admin)' => ['svc_admin', 'user', 'SELECT'],
            'Pengaturan memuat nama pengguna (UserSetting->user)' => ['svc_admin', 'user', 'SELECT'],
        ];
    }

    /** @dataProvider relasiPanel */
    public function test_RP02_relasi_antar_koneksi(string $role, string $tabel, string $hak): void
    {
        $this->assertTrue($this->hasPrivilege($role, $tabel, $hak));
    }
}
