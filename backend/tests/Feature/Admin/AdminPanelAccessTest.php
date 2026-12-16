<?php

namespace Tests\Feature\Admin;

use Tests\Support\CleansJelasData;
use Tests\TestCase;

/** Akses halaman panel admin: wajib login, halaman yang dinonaktifkan benar-benar 404. */
class AdminPanelAccessTest extends TestCase
{
    use CleansJelasData;

    private const HALAMAN = ['manajemen-admin', 'riwayat', 'konten', 'api-key', 'log-aktivitas', 'kelola-user', 'pengaturan-user'];

    public static function halamanProvider(): array
    {
        return array_map(fn ($s) => [$s], self::HALAMAN);
    }

    /** @dataProvider halamanProvider */
    public function test_AP01_tamu_diarahkan_ke_halaman_login(string $slug): void
    {
        $this->get("/admin/$slug")->assertRedirect('/admin/login');
    }

    public static function halamanDapatDibukaProvider(): array
    {
        // api-key dikecualikan: halaman itu memeriksa layanan eksternal setiap dibuka (diuji di ServiceCredentialResourceTest).
        return [['manajemen-admin'], ['riwayat'], ['konten'], ['log-aktivitas'], ['kelola-user'], ['pengaturan-user']];
    }

    /** @dataProvider halamanDapatDibukaProvider */
    public function test_AP02_admin_login_dapat_membuka_halaman(string $slug): void
    {
        $this->actingAsAdmin();

        $this->get("/admin/$slug")->assertSuccessful();
    }

    public static function halamanTanpaTambahProvider(): array
    {
        return [['riwayat'], ['log-aktivitas'], ['kelola-user'], ['pengaturan-user'], ['api-key']];
    }

    /** @dataProvider halamanTanpaTambahProvider */
    public function test_AP03_halaman_tambah_data_dinonaktifkan(string $slug): void
    {
        $this->actingAsAdmin();

        $this->get("/admin/$slug/create")->assertNotFound();
    }

    public function test_AP04_halaman_tambah_konten_dan_admin_dapat_dibuka(): void
    {
        $this->actingAsAdmin();

        $this->get('/admin/konten/create')->assertSuccessful();
        $this->get('/admin/manajemen-admin/create')->assertSuccessful();
    }

    public function test_AP05_root_diarahkan_ke_admin(): void
    {
        $this->get('/')->assertRedirect('/admin');
    }

    public function test_AP06_pengguna_mobile_tidak_bisa_masuk_panel_admin(): void
    {
        $user = $this->createUser('mobile');

        $this->actingAs($user, 'user')->get('/admin/konten')->assertRedirect('/admin/login');
    }
}
