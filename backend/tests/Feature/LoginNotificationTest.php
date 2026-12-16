<?php

namespace Tests\Feature;

use App\Filament\Pages\Auth\Login;
use App\Models\Admin;
use Illuminate\Support\Facades\Hash;
use Livewire\Livewire;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class LoginNotificationTest extends TestCase
{
    use UsesInMemoryDatabase;

    private function makeAdmin(string $username, string $password): Admin
    {
        return Admin::create([
            'username' => $username,
            'password' => Hash::make($password),
        ]);
    }

    public function test_failed_login_sends_notification(): void
    {
        $this->makeAdmin('admin_uji', 'password-benar');

        Livewire::test(Login::class)
            ->fillForm([
                'username' => 'admin_uji',
                'password' => 'password-salah',
            ])
            ->call('authenticate')
            ->assertNotified('Login gagal')
            ->assertHasErrors();
    }

    public function test_failed_login_with_unknown_username_sends_notification(): void
    {
        Livewire::test(Login::class)
            ->fillForm([
                'username' => 'tidak-ada',
                'password' => 'apa-saja',
            ])
            ->call('authenticate')
            ->assertNotified('Login gagal');
    }

    public function test_successful_login_does_not_send_notification(): void
    {
        $this->makeAdmin('admin_benar', 'password-benar');

        Livewire::test(Login::class)
            ->fillForm([
                'username' => 'admin_benar',
                'password' => 'password-benar',
            ])
            ->call('authenticate')
            ->assertNotNotified('Login gagal');
    }

    public function test_empty_form_shows_required_validation_errors(): void
    {
        Livewire::test(Login::class)
            ->fillForm(['username' => '', 'password' => ''])
            ->call('authenticate')
            ->assertHasErrors(['data.username' => 'required', 'data.password' => 'required']);
    }

    public function test_successful_login_authenticates_the_admin_and_is_logged(): void
    {
        $admin = $this->makeAdmin('admin_log', 'password-benar');

        Livewire::test(Login::class)
            ->fillForm(['username' => 'admin_log', 'password' => 'password-benar'])
            ->call('authenticate')
            ->assertHasNoErrors();

        $this->assertAuthenticatedAs($admin, 'admin');
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'login_success']);
    }

    public function test_failed_login_does_not_authenticate_and_is_logged(): void
    {
        $this->makeAdmin('admin_gagal', 'password-benar');

        Livewire::test(Login::class)
            ->fillForm(['username' => 'admin_gagal', 'password' => 'salah'])
            ->call('authenticate');

        $this->assertGuest('admin');
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'login_failed']);
        $this->assertDatabaseMissing('usage_logs', ['jenis_aktivitas' => 'login_success']);
    }
}
