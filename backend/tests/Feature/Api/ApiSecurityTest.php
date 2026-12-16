<?php

namespace Tests\Feature\Api;

use App\Models\History;

/** Keamanan API: autentikasi, otorisasi, injeksi, pengisian massal, kebocoran informasi. */
class ApiSecurityTest extends ApiTestCase
{
    public static function endpointTerproteksi(): array
    {
        return [
            'GET history' => ['GET', '/api/history'],
            'POST history' => ['POST', '/api/history'],
            'DELETE history' => ['DELETE', '/api/history/1'],
            'GET user-setting' => ['GET', '/api/user-setting'],
            'PUT user-setting' => ['PUT', '/api/user-setting'],
            'GET konten' => ['GET', '/api/konten'],
            'POST usage-log' => ['POST', '/api/usage-log'],
        ];
    }

    /** @dataProvider endpointTerproteksi */
    public function test_SC01_semua_endpoint_menolak_request_tanpa_token(string $method, string $uri): void
    {
        $this->api($method, $uri)->assertStatus(401);
    }

    /** @dataProvider endpointTerproteksi */
    public function test_SC02_semua_endpoint_menolak_token_palsu(string $method, string $uri): void
    {
        $this->api($method, $uri, [], 'token-palsu-123')->assertStatus(401);
    }

    public function test_SC03_payload_sql_injection_disimpan_sebagai_teks_biasa(): void
    {
        $user = $this->makeUser('sc03');
        $token = $this->loginAs('token-a', 'sc03');
        $payload = "'); DROP TABLE history; --";

        $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => $payload], $token)->assertStatus(201);
        $this->api('POST', '/api/usage-log', ['jenis_aktivitas' => $payload], $token)->assertStatus(201);

        $this->assertDatabaseHas('history', ['id_user' => $user->id_user, 'teks_hasil' => $payload], 'pgsql_lansia');
        $this->assertGreaterThanOrEqual(1, History::count());
    }

    public function test_SC04_parameter_rute_berisi_sql_injection_tidak_berdampak(): void
    {
        $user = $this->makeUser('sc04');
        $this->createHistory($user, 'zoom', 'jangan terhapus');
        $token = $this->loginAs('token-a', 'sc04');

        $res = $this->api('DELETE', '/api/history/1%20OR%201=1', [], $token);

        $this->assertNotSame(200, $res->status());
        $this->assertDatabaseHas('history', ['teks_hasil' => 'jangan terhapus'], 'pgsql_lansia');
    }

    public function test_SC05_id_user_pada_body_riwayat_diabaikan(): void
    {
        $korban = $this->makeUser('sc05-korban');
        $penyerang = $this->makeUser('sc05-penyerang');
        $token = $this->loginAs('token-p', 'sc05-penyerang');

        $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'sisipan', 'id_user' => $korban->id_user], $token)
            ->assertStatus(201);

        $this->assertDatabaseHas('history', ['teks_hasil' => 'sisipan', 'id_user' => $penyerang->id_user], 'pgsql_lansia');
        $this->assertDatabaseMissing('history', ['teks_hasil' => 'sisipan', 'id_user' => $korban->id_user], 'pgsql_lansia');
    }

    public function test_SC06_akses_data_orang_lain_ditolak_dan_dicatat(): void
    {
        $a = $this->makeUser('sc06-a');
        $b = $this->makeUser('sc06-b');
        $h = $this->createHistory($a, 'zoom', 'privat');
        $tokenB = $this->loginAs('token-b', 'sc06-b');

        $this->api('DELETE', '/api/history/'.$h->id_history, [], $tokenB)->assertStatus(403);

        $this->assertDatabaseHas('usage_logs', ['id_user' => $b->id_user, 'jenis_aktivitas' => 'access_denied'], 'pgsql_lansia');
    }

    public function test_SC07_respons_error_tidak_membocorkan_detail_internal(): void
    {
        $body = $this->api('GET', '/api/history', [], 'token-palsu')->assertStatus(401)->getContent();

        foreach (['vendor/', 'Stack trace', 'SQLSTATE', 'password'] as $bocor) {
            $this->assertStringNotContainsString($bocor, $body);
        }
    }

    public function test_SC08_payload_xss_disimpan_apa_adanya_dan_dikembalikan_sebagai_json(): void
    {
        $this->makeUser('sc08');
        $token = $this->loginAs('token-a', 'sc08');

        $this->api('POST', '/api/history', ['type' => 'tts', 'teks_hasil' => '<script>alert(1)</script>'], $token)->assertStatus(201);

        $res = $this->api('GET', '/api/history', [], $token)->assertOk();
        $this->assertStringContainsString('application/json', $res->headers->get('Content-Type'));
    }

    public function test_SC09_user_tidak_bisa_membaca_pengaturan_user_lain_lewat_parameter(): void
    {
        $a = $this->makeUser('sc09-a');
        $this->createSetting($a, 'en', 1.0);
        $tokenB = $this->loginAs('token-b', 'sc09-b');

        $res = $this->api('GET', '/api/user-setting?id_setting='.$a->id_user, [], $tokenB)->assertOk();

        $res->assertJsonFragment(['bahasa' => 'id']); // milik B (default), bukan milik A
    }

    public function test_SC10_header_authorization_selain_bearer_ditolak(): void
    {
        $this->loginAs('token-a', 'sc10');
        $this->app['auth']->forgetGuards();

        $this->json('GET', '/api/history', [], ['Authorization' => 'Basic dG9rZW4tYTo='])->assertStatus(401);
    }

    public function test_SC11_metode_http_tidak_didukung_ditolak(): void
    {
        $token = $this->loginAs('token-a', 'sc11');

        $this->assertContains($this->api('PATCH', '/api/history', [], $token)->status(), [404, 405]);
        $this->assertContains($this->api('DELETE', '/api/konten', [], $token)->status(), [404, 405]);
    }
}
