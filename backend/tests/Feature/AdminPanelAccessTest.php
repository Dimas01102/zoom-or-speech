<?php

namespace Tests\Feature;

use App\Models\Admin;
use Tests\TestCase;

/**
 * Akses halaman panel admin wajib login, halaman yang dinonaktifkan
 * (tambah/ubah) benar-benar tidak bisa dibuka, dan pengalih bahasa.
 */
class AdminPanelAccessTest extends TestCase
{
    /** slug resource di panel admin */
    private const HALAMAN = [
        'manajemen-admin', 'riwayat', 'konten', 'api-key', 'log-aktivitas', 'kelola-user', 'pengaturan-user',
    ];

    private function admin(): Admin
    {
        $admin = new Admin(['username' => 'penguji']);
        $admin->id_admin = 1;

        return $admin;
    }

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
        // api-key dikecualikan: halaman itu memeriksa layanan eksternal setiap dibuka.
        return [['manajemen-admin'], ['riwayat'], ['konten'], ['log-aktivitas'], ['kelola-user'], ['pengaturan-user']];
    }

    /** @dataProvider halamanDapatDibukaProvider */
    public function test_AP02_admin_login_dapat_membuka_halaman(string $slug): void
    {
        $this->actingAs($this->admin(), 'admin')->get("/admin/$slug")->assertSuccessful();
    }

    public static function halamanTanpaTambahProvider(): array
    {
        return [['riwayat'], ['log-aktivitas'], ['kelola-user'], ['pengaturan-user'], ['api-key']];
    }

    /** @dataProvider halamanTanpaTambahProvider */
    public function test_AP03_halaman_tambah_data_dinonaktifkan(string $slug): void
    {
        $this->actingAs($this->admin(), 'admin')->get("/admin/$slug/create")->assertNotFound();
    }

    public function test_AP04_halaman_tambah_konten_dan_admin_dapat_dibuka(): void
    {
        $this->actingAs($this->admin(), 'admin');

        $this->get('/admin/konten/create')->assertSuccessful();
        $this->get('/admin/manajemen-admin/create')->assertSuccessful();
    }

    public function test_AP05_pengalih_bahasa_menyimpan_pilihan_di_session(): void
    {
        $this->get('/admin/locale/en')->assertRedirect()->assertSessionHas('locale', 'en');
        $this->get('/admin/locale/id')->assertRedirect()->assertSessionHas('locale', 'id');
    }

    public function test_AP06_bahasa_tidak_dikenal_ditolak(): void
    {
        $this->get('/admin/locale/fr')->assertNotFound();
        $this->get('/admin/locale/%3Cscript%3E')->assertNotFound();
    }

    public function test_AP07_root_diarahkan_ke_admin(): void
    {
        $this->get('/')->assertRedirect('/admin');
    }
}