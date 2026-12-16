<?php

namespace Tests\Feature\Api;

class UsageLogApiTest extends ApiTestCase
{
    public function test_UT01_tanpa_token_ditolak(): void
    {
        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => 'scan'])->assertStatus(401);
    }

    public function test_UT02_catat_aktivitas_berhasil(): void
    {
        $user = $this->makeUser('ut02');
        $token = $this->loginAs('token-a', 'ut02');

        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => 'scan_zoom'], $token)
            ->assertStatus(201)->assertJson(['success' => true]);

        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'scan_zoom'], 'pgsql_lansia');
    }

    public function test_UT03_jenis_aktivitas_wajib_dan_maksimal_255(): void
    {
        $token = $this->loginAs('token-a', 'ut03');

        $this->api('POST', '/api/usage-log', [], $token)
            ->assertStatus(422)->assertJsonValidationErrors('jenis_aktivitas');
        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => str_repeat('a', 256)], $token)
            ->assertStatus(422)->assertJsonValidationErrors('jenis_aktivitas');
    }

    public function test_UT04_id_user_diambil_dari_token_bukan_dari_body(): void
    {
        $korban = $this->makeUser('ut04-korban');
        $penyerang = $this->makeUser('ut04-penyerang');
        $token = $this->loginAs('token-p', 'ut04-penyerang');

        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => 'pemalsuan_log', 'id_user' => $korban->id_user], $token)
            ->assertStatus(201);

        $this->assertDatabaseHas('usage_logs', ['id_user' => $penyerang->id_user, 'jenis_aktivitas' => 'pemalsuan_log'], 'pgsql_lansia');
        $this->assertDatabaseMissing('usage_logs', ['id_user' => $korban->id_user, 'jenis_aktivitas' => 'pemalsuan_log'], 'pgsql_lansia');
    }

    public function test_UT05_panjang_tepat_255_diterima(): void
    {
        $token = $this->loginAs('token-a', 'ut05');

        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => str_repeat('a', 255)], $token)->assertStatus(201);
    }

    public function test_UT06_log_tidak_dapat_dibaca_lewat_api_mobile(): void
    {
        $token = $this->loginAs('token-a', 'ut06');

        $this->assertContains($this->api('GET', '/api/usage-log', [], $token)->status(), [404, 405]);
    }
}
