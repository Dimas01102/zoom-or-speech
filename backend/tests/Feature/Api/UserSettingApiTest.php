<?php

namespace Tests\Feature\Api;

class UserSettingApiTest extends ApiTestCase
{
    public function test_ST01_tanpa_token_ditolak(): void
    {
        $this->api('GET', '/api/user-setting')->assertStatus(401);
        $this->api('PUT', '/api/user-setting', ['bahasa' => 'en'])->assertStatus(401);
    }

    public function test_ST02_pengaturan_default_dibuat_otomatis(): void
    {
        $token = $this->loginAs('token-a', 'st02');

        $this->api('GET', '/api/user-setting', [], $token)
            ->assertOk()
            ->assertJsonFragment(['bahasa' => 'id'])
            ->assertJsonPath('kecepatan_suara', 0.5);
    }

    public function test_ST03_ubah_bahasa_dan_kecepatan_suara(): void
    {
        $token = $this->loginAs('token-a', 'st03');

        $this->api('PUT', '/api/user-setting', ['bahasa' => 'en', 'kecepatan_suara' => 0.75], $token)
            ->assertOk()
            ->assertJsonFragment(['bahasa' => 'en'])
            ->assertJsonPath('kecepatan_suara', 0.75);

        $this->api('GET', '/api/user-setting', [], $token)->assertJsonFragment(['bahasa' => 'en']);
    }

    public function test_ST04_bahasa_tidak_valid_ditolak(): void
    {
        $token = $this->loginAs('token-a', 'st04');

        $this->api('PUT', '/api/user-setting', ['bahasa' => 'fr'], $token)
            ->assertStatus(422)->assertJsonValidationErrors('bahasa');
    }

    public function test_ST05_kecepatan_suara_di_luar_batas_ditolak(): void
    {
        $token = $this->loginAs('token-a', 'st05');

        foreach ([0.1, 1.5, 'cepat'] as $nilai) {
            $this->api('PUT', '/api/user-setting', ['kecepatan_suara' => $nilai], $token)
                ->assertStatus(422)->assertJsonValidationErrors('kecepatan_suara');
        }
    }

    public function test_ST06_batas_kecepatan_suara_diterima(): void
    {
        $token = $this->loginAs('token-a', 'st06');

        $this->api('PUT', '/api/user-setting', ['kecepatan_suara' => 0.125], $token)->assertOk();
        $this->api('PUT', '/api/user-setting', ['kecepatan_suara' => 1.0], $token)->assertOk();
    }

    public function test_ST07_pengaturan_antar_pengguna_terpisah(): void
    {
        $tokenA = $this->loginAs('token-a', 'st07-a');
        $tokenB = $this->loginAs('token-b', 'st07-b');

        $this->api('PUT', '/api/user-setting', ['bahasa' => 'en'], $tokenA)->assertOk();

        $this->api('GET', '/api/user-setting', [], $tokenB)->assertJsonFragment(['bahasa' => 'id']);
    }

    public function test_ST08_ubah_sebagian_field_tidak_mengubah_field_lain(): void
    {
        $token = $this->loginAs('token-a', 'st08');
        $this->api('PUT', '/api/user-setting', ['bahasa' => 'en', 'kecepatan_suara' => 0.25], $token)->assertOk();

        $this->api('PUT', '/api/user-setting', ['kecepatan_suara' => 0.5], $token)
            ->assertOk()->assertJsonFragment(['bahasa' => 'en']);
    }

    public function test_ST09_update_tercatat_di_log(): void
    {
        $user = $this->makeUser('st09');
        $token = $this->loginAs('token-a', 'st09');

        $this->api('PUT', '/api/user-setting', ['bahasa' => 'en'], $token)->assertOk();

        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'setting_updated'], 'pgsql_lansia');
    }

    public function test_ST10_body_kosong_tetap_berhasil(): void
    {
        $token = $this->loginAs('token-a', 'st10');

        $this->api('PUT', '/api/user-setting', [], $token)->assertOk();
    }
}
