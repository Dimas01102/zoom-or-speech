<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\Auth\Login;
use App\Models\UsageLog;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class LoginPageTest extends TestCase
{
    use CleansJelasData;

    protected function setUp(): void
    {
        parent::setUp();
        // Filament membatasi login 5x/menit; kosongkan cache agar test tidak saling terkena batas.
        \Illuminate\Support\Facades\Cache::flush();
    }

    public function test_LP01_halaman_login_dapat_dibuka(): void
    {
        $this->get('/admin/login')->assertSuccessful();
    }

    public function test_LP02_login_berhasil_dengan_username_dan_password(): void
    {
        $admin = $this->createAdmin('login', 'password123');

        Livewire::test(Login::class)
            ->fillForm(['username' => $admin->username, 'password' => 'password123'])
            ->call('authenticate')
            ->assertHasNoFormErrors()
            ->assertRedirect();

        $this->assertAuthenticatedAs($admin, 'admin');
    }

    public function test_LP03_password_salah_menampilkan_notifikasi_login_gagal(): void
    {
        $admin = $this->createAdmin('login', 'password123');

        Livewire::test(Login::class)
            ->fillForm(['username' => $admin->username, 'password' => 'salah'])
            ->call('authenticate')
            ->assertNotified('Login gagal');

        $this->assertGuest('admin');
    }

    public function test_LP04_username_tidak_ada_menampilkan_notifikasi_login_gagal(): void
    {
        Livewire::test(Login::class)
            ->fillForm(['username' => $this->tag.'_tidak_ada', 'password' => 'apa-saja'])
            ->call('authenticate')
            ->assertNotified('Login gagal');
    }

    public function test_LP05_form_kosong_ditolak(): void
    {
        Livewire::test(Login::class)
            ->fillForm(['username' => '', 'password' => ''])
            ->call('authenticate')
            ->assertHasFormErrors(['username' => 'required', 'password' => 'required']);
    }

    public function test_LP06_login_berhasil_tercatat_di_log(): void
    {
        $admin = $this->createAdmin('login', 'password123');
        $sebelum = UsageLog::where('jenis_aktivitas', 'login_success')->count();

        Livewire::test(Login::class)
            ->fillForm(['username' => $admin->username, 'password' => 'password123'])
            ->call('authenticate');

        $this->assertSame($sebelum + 1, UsageLog::where('jenis_aktivitas', 'login_success')->count());
    }

    public function test_LP07_login_gagal_tercatat_di_log(): void
    {
        $sebelum = UsageLog::where('jenis_aktivitas', 'login_failed')->count();

        Livewire::test(Login::class)
            ->fillForm(['username' => $this->tag.'_x', 'password' => 'salah'])
            ->call('authenticate');

        $this->assertSame($sebelum + 1, UsageLog::where('jenis_aktivitas', 'login_failed')->count());
    }

    public function test_LP08_logout_tercatat_di_log(): void
    {
        $this->actingAsAdmin();
        $sebelum = UsageLog::where('jenis_aktivitas', 'logout')->count();

        $this->post('/admin/logout');

        $this->assertSame($sebelum + 1, UsageLog::where('jenis_aktivitas', 'logout')->count());
        $this->assertGuest('admin');
    }

    public function test_LP09_username_dengan_payload_sql_injection_ditolak(): void
    {
        Livewire::test(Login::class)
            ->fillForm(['username' => "' OR '1'='1", 'password' => "' OR '1'='1"])
            ->call('authenticate')
            ->assertNotified('Login gagal');

        $this->assertGuest('admin');
    }

    public function test_LP10_sudah_login_diarahkan_dari_halaman_login(): void
    {
        $this->actingAsAdmin();

        $this->get('/admin/login')->assertRedirect();
    }
}
