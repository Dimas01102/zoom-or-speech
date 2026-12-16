<?php

namespace Tests\Feature\Api;

use App\Models\History;
use App\Models\UsageLog;

class HistoryApiTest extends ApiTestCase
{
    public function test_HT01_tanpa_token_ditolak(): void
    {
        $this->api('GET', '/api/history')->assertStatus(401);
        $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'x'])->assertStatus(401);
        $this->api('DELETE', '/api/history/1')->assertStatus(401);
    }

    public function test_HT02_simpan_riwayat_zoom_berhasil(): void
    {
        $token = $this->loginAs('token-a', 'ht02');

        $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'Halo dunia'], $token)
            ->assertStatus(201)
            ->assertJsonFragment(['type' => 'zoom', 'teks_hasil' => 'Halo dunia']);
    }

    public function test_HT03_simpan_riwayat_tts_berhasil(): void
    {
        $token = $this->loginAs('token-a', 'ht03');

        $this->api('POST', '/api/history', ['type' => 'tts', 'teks_hasil' => 'Bacakan ini'], $token)
            ->assertStatus(201);
    }

    public function test_HT04_type_tidak_valid_ditolak(): void
    {
        $token = $this->loginAs('token-a', 'ht04');

        $this->api('POST', '/api/history', ['type' => 'video', 'teks_hasil' => 'x'], $token)
            ->assertStatus(422)->assertJsonValidationErrors('type');
    }

    public function test_HT05_teks_hasil_wajib(): void
    {
        $token = $this->loginAs('token-a', 'ht05');

        $this->api('POST', '/api/history', ['type' => 'zoom'], $token)
            ->assertStatus(422)->assertJsonValidationErrors('teks_hasil');
    }

    public function test_HT06_daftar_riwayat_hanya_milik_sendiri_dan_terbaru_dulu(): void
    {
        $a = $this->makeUser('ht06-a');
        $b = $this->makeUser('ht06-b');
        History::create(['id_user' => $a->id_user, 'waktu_scan' => now()->subHour(), 'type' => 'zoom', 'teks_hasil' => 'A-lama']);
        History::create(['id_user' => $a->id_user, 'waktu_scan' => now(), 'type' => 'tts', 'teks_hasil' => 'A-baru']);
        History::create(['id_user' => $b->id_user, 'waktu_scan' => now(), 'type' => 'zoom', 'teks_hasil' => 'B-rahasia']);

        $token = $this->loginAs('token-a', 'ht06-a');
        $res = $this->api('GET', '/api/history', [], $token)->assertOk();

        $res->assertJsonCount(2);
        $res->assertJsonPath('0.teks_hasil', 'A-baru');
        $this->assertStringNotContainsString('B-rahasia', $res->getContent());
    }

    public function test_HT07_hapus_riwayat_milik_sendiri_berhasil(): void
    {
        $a = $this->makeUser('ht07');
        $h = $this->createHistory($a, 'zoom', 'hapus aku');

        $token = $this->loginAs('token-a', 'ht07');
        $this->api('DELETE', '/api/history/'.$h->id_history, [], $token)
            ->assertOk()->assertJson(['success' => true]);

        $this->assertDatabaseMissing('history', ['id_history' => $h->id_history], 'pgsql_lansia');
    }

    public function test_HT08_hapus_riwayat_milik_orang_lain_ditolak(): void
    {
        $a = $this->makeUser('ht08-a');
        $this->makeUser('ht08-b');
        $h = $this->createHistory($a, 'zoom', 'milik A');

        $tokenB = $this->loginAs('token-b', 'ht08-b');
        $this->api('DELETE', '/api/history/'.$h->id_history, [], $tokenB)->assertStatus(403);

        $this->assertDatabaseHas('history', ['id_history' => $h->id_history], 'pgsql_lansia');
    }

    public function test_HT09_hapus_riwayat_tidak_ada_404(): void
    {
        $token = $this->loginAs('token-a', 'ht09');

        $this->api('DELETE', '/api/history/99999999', [], $token)->assertStatus(404);
    }

    public function test_HT10_simpan_riwayat_dengan_gambar(): void
    {
        $token = $this->loginAs('token-a', 'ht10');

        $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'ada gambar', 'gambar' => 'QUJD'], $token)
            ->assertStatus(201);

        $this->assertDatabaseHas('history', ['teks_hasil' => 'ada gambar', 'gambar' => 'QUJD'], 'pgsql_lansia');
    }

    public function test_HT11_gambar_boleh_kosong(): void
    {
        $token = $this->loginAs('token-a', 'ht11');

        $this->api('POST', '/api/history', ['type' => 'tts', 'teks_hasil' => 'tanpa gambar', 'gambar' => null], $token)
            ->assertStatus(201);
    }

    public function test_HT12_simpan_dan_hapus_riwayat_tercatat_di_log(): void
    {
        $user = $this->makeUser('ht12');
        $token = $this->loginAs('token-a', 'ht12');

        $id = $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'log'], $token)
            ->assertStatus(201)->json('id_history');
        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'history_created'], 'pgsql_lansia');

        $this->api('DELETE', '/api/history/'.$id, [], $token)->assertOk();
        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'history_deleted'], 'pgsql_lansia');
    }

    public function test_HT13_riwayat_baru_memiliki_waktu_scan_dari_server(): void
    {
        $token = $this->loginAs('token-a', 'ht13');

        $res = $this->api('POST', '/api/history', ['type' => 'zoom', 'teks_hasil' => 'waktu', 'waktu_scan' => '2000-01-01 00:00:00'], $token)
            ->assertStatus(201);

        $this->assertStringNotContainsString('2000-01-01', (string) $res->json('waktu_scan'));
    }

    public function test_HT14_riwayat_kosong_mengembalikan_array_kosong(): void
    {
        $token = $this->loginAs('token-a', 'ht14');

        $this->api('GET', '/api/history', [], $token)->assertOk()->assertExactJson([]);
    }
}
