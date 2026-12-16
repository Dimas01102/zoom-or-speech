<?php

namespace Tests\Feature\Api;

use App\Models\User;

class AuthApiTest extends ApiTestCase
{
    public function test_AT01_sync_login_tanpa_token_ditolak(): void
    {
        $this->api('POST', '/api/auth/login', ['username' => 'Budi'])
            ->assertStatus(401)
            ->assertJson(['message' => 'Token tidak ada.']);
    }

    public function test_AT02_sync_login_token_tidak_valid_ditolak(): void
    {
        $this->api('POST', '/api/auth/login', ['username' => 'Budi'], 'token-palsu')
            ->assertStatus(401)
            ->assertJson(['message' => 'Token tidak valid.']);
    }

    public function test_AT03_sync_login_membuat_user_baru(): void
    {
        $token = $this->loginAs('token-a', 'at03');

        $this->api('POST', '/api/auth/login', ['username' => 'Budi', 'email' => 'budi@example.com'], $token)
            ->assertOk()
            ->assertJsonFragment(['firebase_uid' => $this->uid('at03'), 'username' => 'Budi']);

        $this->assertDatabaseHas('user', ['firebase_uid' => $this->uid('at03'), 'username' => 'Budi']);
    }

    public function test_AT04_sync_login_dua_kali_tidak_membuat_duplikat(): void
    {
        $token = $this->loginAs('token-a', 'at04');

        $this->api('POST', '/api/auth/login', ['username' => 'Lama'], $token)->assertOk();
        $this->api('POST', '/api/auth/login', ['username' => 'Baru'], $token)->assertOk();

        $this->assertSame(1, User::where('firebase_uid', $this->uid('at04'))->count());
        $this->assertSame('Baru', User::where('firebase_uid', $this->uid('at04'))->value('username'));
    }

    public function test_AT05_username_wajib_diisi(): void
    {
        $token = $this->loginAs('token-a', 'at05');

        $this->api('POST', '/api/auth/login', [], $token)
            ->assertStatus(422)->assertJsonValidationErrors('username');
    }

    public function test_AT06_format_email_divalidasi(): void
    {
        $token = $this->loginAs('token-a', 'at06');

        $this->api('POST', '/api/auth/login', ['username' => 'Budi', 'email' => 'bukan-email'], $token)
            ->assertStatus(422)->assertJsonValidationErrors('email');
    }

    public function test_AT07_login_dibatasi_10_kali_per_menit(): void
    {
        for ($i = 1; $i <= 10; $i++) {
            $this->api('POST', '/api/auth/login', ['username' => 'x'], 'token-palsu')->assertStatus(401);
        }

        $this->api('POST', '/api/auth/login', ['username' => 'x'], 'token-palsu')->assertStatus(429);
    }

    public function test_AT08_token_palsu_dicatat_sebagai_login_failed(): void
    {
        $sebelum = \App\Models\UsageLog::where('jenis_aktivitas', 'login_failed')->count();

        $this->api('GET', '/api/history', [], 'token-palsu')->assertStatus(401);

        $this->assertGreaterThan($sebelum, \App\Models\UsageLog::where('jenis_aktivitas', 'login_failed')->count());
    }

    public function test_AT09_user_lama_dilengkapi_data_dari_token_tanpa_menimpa(): void
    {
        $user = $this->makeUser('at09', 'Nama Asli');
        $token = $this->loginAs('token-a', 'at09', 'Nama Dari Token', 'baru@example.com');

        $this->api('GET', '/api/user-setting', [], $token)->assertOk();

        $user->refresh();
        $this->assertSame('Nama Asli', $user->username);   // tidak ditimpa
        $this->assertSame('baru@example.com', $user->email); // email kosong dilengkapi
    }

    public function test_AT10_user_baru_dari_token_tamu_memakai_nama_default(): void
    {
        $token = $this->loginAs('token-a', 'at10', null, null);

        $this->api('GET', '/api/user-setting', [], $token)->assertOk();

        $this->assertSame('Pengguna', User::where('firebase_uid', $this->uid('at10'))->value('username'));
    }
}
